"""Run all offline Neovim checks, preserving the standalone CLI."""

import sys
import unittest
from pathlib import Path


def load_tests(loader, tests, pattern):
    directory = str(Path(__file__).with_name("nvim"))
    return loader.discover(directory, top_level_dir=directory)


if __name__ == "__main__":
    sys.dont_write_bytecode = True
    unittest.main()
