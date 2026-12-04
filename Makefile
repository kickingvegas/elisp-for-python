##
# Copyright 2026 Charles Y. Choi
#
# This program is free software; you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.

# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.

# You should have received a copy of the GNU General Public License
# along with this program.  If not, see <https://www.gnu.org/licenses/>.

## Requirements
# - Python 3.11+
# - GNU awk 5.3+
# - Python semver
# - Bash

## User Actions
# To run test suite:
#   $ make tests

# To update development branch with fetch and pull
#   $ make checkout-development

# To create a pull request on the development branch:
#   $ make create-pr

# Bumping development version after PR is merged:
#   $ make BUMP_LEVEL=prerelease bump

# To create a pull request on the main branch:
#   $ make create-release-pr

# To create a new release tag (only after merging create-release-pr):
#   $ make BUMP_LEVEL={patch|minor|major} create-release-tag

# To setup for new sprint development:
#   $ make new-sprint

LISP_DIR=./lisp
PACKAGE_NAME=README
MAIN_DOC=$(realpath README.org)

TIMESTAMP := $(shell /bin/date "+%Y%m%d_%H%M%S")
VERSION := $(shell ./scripts/read-version.sh $(MAIN_DOC))
# BUMP_LEVEL: major|minor|patch|prerelease|build
BUMP_LEVEL=patch
VERSION_BUMP := $(shell python -m semver bump $(BUMP_LEVEL) $(VERSION))
VERSION_LAST_TAG := $(shell git tag --sort=-creatordate | head -n 1)
EMACS_ELPA_DIR=$(HOME)/.config/emacs/elpa

ifdef EMACS_APP_EXEC
  EXEC_NAME=$(EMACS_APP_EXEC)
else
  EXEC_NAME=emacs
endif

.PHONY: tests					\
regression					\
package-lint					\
clean						\
create-pr					\
bump-project					\
bump						\
checkout-development				\
checkout-main					\
sync-development-with-main			\
new-sprint					\
new-branch					\
create-merge-development-branch			\
create-pr					\
create-release-pr				\
create-release-tag				\
create-gh-release				\
status


## Bump Patch Version
bump-project:
	sed -i 's/Version: $(VERSION)/Version: $(VERSION_BUMP)/' $(MAIN_DOC)

# # bump-anju-info: VERSION_BUMP:=$(shell python -m semver nextver $(VERSION) $(BUMP_LEVEL))
# bump-anju-info:
# 	sed -i 's/+MACRO: version $(VERSION)/+MACRO: version $(VERSION_BUMP)/' docs/$(PACKAGE_NAME).org
# 	make -C docs $(PACKAGE_NAME).texi

bump: bump-project
	git commit -m 'Bump version to $(VERSION_BUMP)' \
$(MAIN_DOC)
	git push

checkout-development:
	git checkout development
	git branch --set-upstream-to=origin/development development
	git fetch origin --prune
	git pull

checkout-main:
	git checkout main
	git branch --set-upstream-to=origin/main main
	git fetch origin --prune
	git pull

sync-development-with-main: checkout-main checkout-development
	git merge main


new-sprint: VERSION_BUMP:=$(shell python -m semver nextver $(VERSION) prerelease)
new-sprint: sync-development-with-main bump

ifdef BRANCH
new-branch: checkout-development
	git checkout -b $(BRANCH)
	git push -u origin $(BRANCH)
endif

create-merge-development-branch: checkout-development
	git checkout -b merge-development-to-main-$(TIMESTAMP)
	git push --set-upstream origin merge-development-to-main-$(TIMESTAMP)

## Create GitHub pull request for development
create-pr:
	gh pr create --base development --fill

create-patch-pr:
	gh pr create --base main --fill

## Create GitHub pull request for release
create-release-pr: create-merge-development-branch
	gh pr create --base main \
--title "Merge development to main $(TIMESTAMP)" \
--fill-verbose

create-release-tag: checkout-main bump
	git tag $(VERSION_BUMP)
	git push origin $(VERSION_BUMP)

create-gh-release: VERSION_BUMP:=$(shell python -m semver nextver $(VERSION) $(BUMP_LEVEL))
create-gh-release: create-release-tag
	gh release create --draft --title v$(VERSION_BUMP) --generate-notes $(VERSION_BUMP)

html:
	mkdir $@

html/main.css: main.css
	cp -f $< $@

html/index.html: html $(PACKAGE_NAME).html html/main.css
	cp -f $(PACKAGE_NAME).html $@


$(PACKAGE_NAME).html: $(PACKAGE_NAME).org
	$(EXEC_NAME) -Q --batch -l efp-export.el $(PACKAGE_NAME).org	\
-L $(EMACS_ELPA_DIR)/htmlize-current					\
--eval "(org-html-export-to-html)"

.PHONY: open-html
open-html: html/index.html
	open html/index.html

status:
	git status

clean:
	- rm $(PACKAGE_NAME).html
	- rm -rf html
