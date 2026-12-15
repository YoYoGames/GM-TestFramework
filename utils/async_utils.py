import asyncio
import os
import sys
import psutil
import signal

from utils.logging_utils import LOGGER

import asyncio

def kill_process_tree(pid: int, sig=signal.SIGTERM):
    """
    Kills a process and all its subprocesses.
    
    Args:
        pid (int): The process ID of the main process to kill.
        sig: The signal to send to the processes. Default is SIGTERM.
    """
    try:
        parent = psutil.Process(pid)
        children = parent.children(recursive=True)
        
        # Terminate child processes
        for child in children:
            try:
                child.send_signal(sig)
            except psutil.NoSuchProcess:
                pass  # The process is already terminated
        
        # Terminate the parent process
        parent.send_signal(sig)
    except psutil.NoSuchProcess:
        pass  # The parent process is already terminated

async def run_exe(exe_path, args, extra_env: dict[str, str] | None = None) -> asyncio.subprocess.Process:

    LOGGER.info(f'Running {exe_path} with arguments {args}')

    # Start from current environment and extend with any overrides
    env = os.environ.copy()
    if extra_env:
        env.update(extra_env)

    process = await asyncio.create_subprocess_exec(
        exe_path,
        *args,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.STDOUT,
        env=env,
    )
    return process

class ExecutableKeepsExiting(RuntimeError):
    """The executable keeps ending on its own, before any client connected, so the run cannot finish (e.g. the project does not compile)."""

def terminate_if_running(process: asyncio.subprocess.Process):
    """Ask the process to end, if it is still there. Once it has exited, asyncio no longer knows the process and terminate() raises."""
    try:
        process.terminate()
    except ProcessLookupError:
        pass

async def run_and_monitor_exe(exe_path: str, args: list[str], stop_event: asyncio.Event, reboot_event: asyncio.Event, restart_delay: float = 0.5, extra_env: dict[str, str] | None = None, max_unexpected_exits: int = 3, client_connected: asyncio.Event | None = None):
    # Exits we did not ask for (not a stop or a reboot) before any client connected, one after the other. A run
    # that dies on its own, e.g. because the project did not compile, would otherwise leave this loop waiting for
    # an event that only a connected client can set, so the job sat there until the CI timeout cancelled it.
    # client_connected is set by the server when a client connects; an exit after that is a game that went away
    # part way through a run, which is restarted as before and is not counted.
    unexpected_exits = 0

    while not stop_event.is_set():
        LOGGER.info(f"Starting executable: {exe_path} with arguments: {args}")

        # Start the subprocess
        if client_connected is not None:
            client_connected.clear()
        process = await run_exe(exe_path, args, extra_env=extra_env)
        exited_on_its_own = False

        # Capture the output and monitor the process
        try:
            # Run the output capture concurrently with the monitoring logic
            capture_task = asyncio.create_task(capture_output(process, stop_event))

            while True:
                if stop_event.is_set():
                    LOGGER.info("Stop event detected. Terminating the process.")
                    terminate_if_running(process)
                    await process.wait()
                    break

                if reboot_event.is_set():
                    LOGGER.info("Reboot event detected. Terminating the process.")
                    kill_process_tree(process.pid)
                    terminate_if_running(process)  # Terminate the process first
                    await process.wait()

                    LOGGER.info("Canceling capture task due to reboot.")
                    capture_task.cancel()

                    # Wait for the capture task to finish handling the cancellation
                    await asyncio.gather(capture_task, return_exceptions=True)

                    reboot_event.clear()
                    break

                if process.returncode is not None:
                    # The process ended by itself. A client that lost its connection sets the reboot event at about
                    # the same time, so give that a moment to arrive before treating this as an unexpected exit.
                    for _ in range(20):
                        if stop_event.is_set() or reboot_event.is_set():
                            break
                        await asyncio.sleep(0.1)

                    if not stop_event.is_set() and not reboot_event.is_set():
                        await asyncio.gather(capture_task, return_exceptions=True)
                        exited_on_its_own = True
                        break
                    continue

                await asyncio.sleep(0.1)  # Sleep briefly to prevent busy-waiting

            LOGGER.info(f"Executable {exe_path} exited with return code {process.returncode}")

        except Exception as e:
            LOGGER.error(f"An error occurred: {str(e)}")

        if exited_on_its_own and not (client_connected is not None and client_connected.is_set()):
            unexpected_exits += 1
            LOGGER.error(f"Executable {exe_path} exited with return code {process.returncode} on its own ({unexpected_exits} of {max_unexpected_exits} in a row).")
            if unexpected_exits >= max_unexpected_exits:
                raise ExecutableKeepsExiting(f"{exe_path} exited {unexpected_exits} times in a row with return code {process.returncode} without finishing the run. Check its output above, e.g. for compile errors.")
        else:
            # Stopped, rebooted, or it went away after a client had connected: the run got somewhere
            unexpected_exits = 0

        await asyncio.sleep(restart_delay)

        if stop_event.is_set():
            LOGGER.info("Stop event set, terminating the monitoring loop.")
            break

        LOGGER.info("Restarting the executable...")

    LOGGER.info("Monitoring loop terminated.")

async def capture_output(process: asyncio.subprocess.Process, stop_event: asyncio.Event, collect: bool = False):
    chunks = [] if collect else None

    while True:
        try:
            stdout_chunk = await process.stdout.read(4096)
            if not stdout_chunk:
                break

            decoded_output = stdout_chunk.decode('utf-8')
            if chunks is not None:
                chunks.append(decoded_output)
            print(decoded_output, end='')
            sys.stdout.flush()

            if stop_event.is_set():
                break

        except Exception as e:
            LOGGER.error(f"Error while capturing output: {e}")
            break

    return ''.join(chunks) if chunks is not None else ''

async def wait_for_space_key(stop_event: asyncio.Event = None):
    async def check_keypress_unix():
        import termios, tty
        fd = sys.stdin.fileno()
        old_settings = termios.tcgetattr(fd)
        try:
            tty.setcbreak(fd)
            loop = asyncio.get_running_loop()
            while True:
                if stop_event and stop_event.is_set():
                    break
                await loop.run_in_executor(None, sys.stdin.read, 1)
                if sys.stdin.read(1) == ' ':
                    LOGGER.info("Space key pressed. Stopping server.")
                    if stop_event:
                        stop_event.set()  # Signal to stop the server
                    break
        finally:
            termios.tcsetattr(fd, termios.TCSADRAIN, old_settings)

    async def check_keypress_win():
        import msvcrt
        while True:
            if stop_event and stop_event.is_set():
                break
            await asyncio.sleep(0.1)
            if msvcrt.kbhit() and msvcrt.getch() == b' ':
                LOGGER.info("Space key pressed. Stopping server.")
                if stop_event:
                    stop_event.set()  # Signal to stop the server
                break

    if "CI" in os.environ:
        LOGGER.info("CI environment detected. Skipping wait for space key.")
        return

    LOGGER.info("Press the space key to stop the server...")
    if sys.platform == 'win32':
        await check_keypress_win()
    else:
        await check_keypress_unix()

async def run_and_capture(exe_path: str, args: list[str], extra_env: dict[str, str] | None = None, timeout: float | None = None):
    # Create a stop event for capturing output
    stop_event = asyncio.Event()

    # Start the subprocess
    process = await run_exe(exe_path, args, extra_env=extra_env)

    try:
        # Capture the output, bounded by timeout if provided so a hung/looping
        # process (e.g. igor.exe endlessly retrying a download) fails fast
        # instead of blocking until the outer CI job timeout kills things.
        stdout_output = await asyncio.wait_for(capture_output(process, stop_event, collect=True), timeout=timeout)

        # Wait for the subprocess to exit
        await asyncio.wait_for(process.wait(), timeout=timeout)
    except (asyncio.TimeoutError, asyncio.CancelledError) as e:
        LOGGER.error(f"'{exe_path}' {'timed out after ' + str(timeout) + 's' if isinstance(e, asyncio.TimeoutError) else 'was cancelled'}; killing process tree (pid={process.pid})")
        kill_process_tree(process.pid)
        try:
            await asyncio.wait_for(process.wait(), timeout=10)
        except (asyncio.TimeoutError, ProcessLookupError):
            pass

        if isinstance(e, asyncio.TimeoutError):
            raise TimeoutError(f"'{exe_path}' did not complete within {timeout} seconds") from e
        raise
    finally:
        # Ensure the stop event is set to clean up the capture task
        stop_event.set()

    LOGGER.info(f'Process completed')
    return stdout_output

