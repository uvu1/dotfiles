.DEFAULT_GOAL := help
.PHONY: help apply update check test upgrade

help:
	@printf '%s\n' 'make apply               Apply the local checkout' \
	  'make update              Fast-forward master and apply' \
	  'make upgrade <target>... Update dependencies (all for every group)' \
	  'make check               Evaluate all configurations' \
	  'make test                Test the built local profile without switching'

apply:
	@scripts/profile apply

update:
	@scripts/profile check
	@scripts/update
	@$(MAKE) apply

check:
	nix flake check --no-build --all-systems --no-write-lock-file
	nix eval --impure --file tests/check-profiles.nix

test:
	@python3 -B -m unittest discover -s tests -p 'test_upgrade*.py'
	@python3 -B tests/test_make.py
	@scripts/profile test

# Consume only known groups as extra goals; never run apply alongside upgrade.
groups := all nix brew nvim pi herdr ai
ifneq ($(filter upgrade,$(MAKECMDGOALS)),)
ifneq ($(firstword $(MAKECMDGOALS)),upgrade)
$(error Use make upgrade <target>...)
endif
targets := $(wordlist 2,$(words $(MAKECMDGOALS)),$(MAKECMDGOALS))
ifneq ($(filter-out $(groups),$(targets)),)
$(error Expected one or more of: $(groups))
endif
ifneq ($(filter all,$(targets)),)
ifneq ($(targets),all)
$(error Use all by itself)
endif
endif
.PHONY: $(groups)
$(groups): ;
endif

upgrade: export MAKE := $(MAKE)
upgrade:
ifdef targets
	@scripts/upgrade $(targets)
else
	@echo 'Usage: make upgrade <target>...  [$(groups)]'
endif
