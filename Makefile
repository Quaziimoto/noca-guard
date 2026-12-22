# Copyright (C) 2026 Quasimoto
# SPDX-License-Identifier: GPL-3.0-or-later
SYSCONFDIR ?= /etc
INITD = $(DESTDIR)$(SYSCONFDIR)/init.d/noca-guard
CONFD = $(DESTDIR)$(SYSCONFDIR)/conf.d/noca-guard

.PHONY: help install uninstall test
help:
	@echo "make install | uninstall | test"

# Existing settings are kept.
install:
	install -D -m 755 noca-guard.initd "$(INITD)"
	test -e "$(CONFD)" || install -D -m 644 noca-guard.confd "$(CONFD)"

uninstall:
	rm -f "$(INITD)" "$(CONFD)"

test:
	sh ./test.sh
