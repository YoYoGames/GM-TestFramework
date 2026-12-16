import asyncio
import json
import os
from pathlib import Path
import argparse
import subprocess
import sys
from dotenv import load_dotenv

from classes.model.TestFrameworkResult import TestFrameworkResult
from utils import (data_utils, file_utils, logging_utils)
from utils.logging_utils import LOGGER
from classes.commands.IgorRunTestsCommand import IgorRunTestsCommand
from classes.commands.RunTestsCommand import RunTestsCommand
from classes.commands.RunServerCommand import RunServerCommand
from utils.path_utils import ROOT_DIR

def install_dependencies():
    launcher_folder = Path(__file__).parent
    subprocess.check_call([sys.executable, "-m", "pip", "install", "-r", launcher_folder / "requirements.txt"])

def filter_scoped_entries(config_args):
    """Separate scoped and non-scoped config arguments."""
    non_scoped_args = {k: v for k, v in config_args.items() if '.' not in k}
    scoped_args = {k: v for k, v in config_args.items() if '.' in k}
    return non_scoped_args, scoped_args

def merge_config_and_cli_args(config_args, cli_args):
    """
    Merge config args with CLI args, with CLI args taking precedence.
    CLI args can come in two forms:
      1. Key-value pairs: ['--key', 'value']
      2. Flags: ['--flag']
    In the second case, the value for the flag will be None.
    
    CLI args take precedence over config args.
    """
    cli_args_dict = {}
    i = 0
    while i < len(cli_args):
        arg = cli_args[i]
        
        if arg.startswith('--'):
            # Potential key
            key = arg.lstrip('--')
            # Check if next element exists and is not another flag
            if i + 1 < len(cli_args) and not cli_args[i + 1].startswith('--'):
                # Next element is a value
                value = cli_args[i + 1]
                i += 2  # Skip to the element after the value
            else:
                # No value provided, treat as a flag
                value = None
                i += 1  # Move to the next argument
                
            cli_args_dict[key] = value
        else:
            # If for some reason we have a non '--' arg where we didn't expect it,
            # just move on. Generally shouldn't happen if usage is correct.
            i += 1

    # Merge CLI args into config args, with CLI args taking precedence
    config_args.update(cli_args_dict)
    
    return config_args

def load_config_and_merge_with_cli_args():
    # Initial parser for the --config-file
    config_parser = argparse.ArgumentParser(add_help=False)
    config_parser.add_argument('-cf', '--config-file', type=str, help='Path to configuration file.')
    config_parser.add_argument('-i', '--install', action='store_true', help='Should install dependencies.')
    args, remaining_argv = config_parser.parse_known_args()

    config_args = {}
    scoped_args = {}

    # Check if a config file was provided and load it
    if args.config_file:
        raw_config_args = file_utils.read_data_from_json(args.config_file)
        # Separate scoped and non-scoped entries
        config_args, scoped_args = filter_scoped_entries(raw_config_args)

    # Separate command from remaining arguments
    if remaining_argv:
        command = remaining_argv[0]
        command_args = remaining_argv[1:]
    else:
        command = None
        command_args = []

    # Merge config args with command args, allowing CLI args to take precedence
    merged_args = merge_config_and_cli_args(config_args, command_args)

    # Reconstruct remaining_argv from merged_args. List-valued JSON entries are
    # represented as repeated command-line options for argparse ``append``
    # arguments.
    remaining_argv = []
    for key, value in merged_args.items():
        if isinstance(value, list):
            remaining_argv.extend(f'--{key}={item}' for item in value)
        else:
            remaining_argv.append(f'--{key}' if value is None else f'--{key}={value}')
    
    # Add the original command and non-flag CLI arguments back
    if command:
        remaining_argv.insert(0, command)

    return args, remaining_argv, scoped_args

def check_xml_json_pairs_and_failures(directory):
    # Convert the directory to a Path object
    directory = Path(directory)
    
    # Get lists of XML and JSON files in the directory
    xml_files = set(f.stem for f in directory.glob('*.xml'))
    json_files = set(f.stem for f in directory.glob('*.json'))
    
    # Check if there are no XML or JSON files
    if not xml_files and not json_files:
        raise FileNotFoundError("No XML or JSON files found in the directory.")
    
    # Find files that are missing pairs
    missing_pairs = xml_files.symmetric_difference(json_files)
    
    if missing_pairs:
        raise ValueError(f"Missing pairs for the following files: {', '.join(missing_pairs)}")
    
    # Now check each JSON file for failures or expired tests
    failed = False
    full_summary = {}
    for json_file in directory.glob('*.json'):
        with open(json_file) as f:
            data: dict = json.load(f)
            result = TestFrameworkResult(**data)
            key = json_file.stem.lower().replace(' ', '_')
            summary = result.to_summary()
            full_summary[key] = summary
            if summary.get('status') == 'failed':
                failed = True

    LOGGER.debug(f"Test summary:\n{data_utils.json_stringify(full_summary)}")

    return failed

# Set this to 1 to exit 0 when the run finished but some tests failed or expired. A run that crashed, or that
# produced no results, still exits non-zero.
IGNORE_TEST_FAILURES_ENV = 'GM_TF_IGNORE_TEST_FAILURES'

def ignore_test_failures() -> bool:
    return os.environ.get(IGNORE_TEST_FAILURES_ENV) == '1'

# Execution
async def main():

    # Get the current working directory
    current_working_directory = Path.cwd()

    # Get the directory where the script is located
    script_directory = Path(__file__).resolve().parent

    # Check if the script is being run from its actual directory
    if current_working_directory != script_directory:
        LOGGER.error(f"Error: The script is being run from {current_working_directory}, but it must be run from {script_directory}.")
        sys.exit(1)  # Exit the script with a non-zero status code
    else:
        LOGGER.info("Script is being run from the correct directory.")

    # Configure our logger
    logging_utils.config_logger()
  
    # Load .env if it exists
    load_dotenv()

    # Load configuration and merge with CLI args
    args, remaining_argv, scoped_args = load_config_and_merge_with_cli_args()

    # Setup the main parser and subparsers for the actual commands
    parser = argparse.ArgumentParser(description='TestFramework Tools')
    subparsers = parser.add_subparsers(dest='command', required=True)

    # Register commands with the parser
    IgorRunTestsCommand.register_command(subparsers)
    RunTestsCommand.register_command(subparsers)
    RunServerCommand.register_command(subparsers)

    # Parse remaining command-line arguments
    args = parser.parse_args(remaining_argv)

    # Add the scoped args into the `project_config` variable inside the args namespace
    setattr(args, 'project_config', scoped_args)
    setattr(args, 'base_folder', ROOT_DIR)

    # Check if it is a valid command
    if hasattr(args, 'command_class'):
        cmd = args.command_class(args)
        await cmd.execute()
    else:
        LOGGER.error("Unknown command. Please use a registered command.")
        exit(1)

    # Check the results. This raises, and so exits with a non-zero code, when the run produced no usable results
    # (nothing built, nothing ran).
    if args.command_class in [IgorRunTestsCommand, RunTestsCommand]:
        directory = ROOT_DIR / 'results'
        failed = check_xml_json_pairs_and_failures(directory)        
        if failed:
            LOGGER.error(f"Failed or Expired tests found!")
            if ignore_test_failures():
                # launcher.bat, which the CI workflows use, sets this: they read the failures from the results
                # (tf_compare decides a pull request by the tests it changes), not from the exit code.
                LOGGER.info(f"Not failing the run for them, {IGNORE_TEST_FAILURES_ENV} is set.")
            else:
                exit(1)
        else:
            LOGGER.info("All tests passed successfully, no Failed or Expired tests found.")


if __name__ == "__main__":
    asyncio.run(main())
