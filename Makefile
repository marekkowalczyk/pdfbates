PREFIX ?= /usr/local
BINDIR := $(PREFIX)/bin

.PHONY: install uninstall test hooks

install:
	mkdir -p "$(BINDIR)"
	ln -sf "$(CURDIR)/pdfbates" "$(BINDIR)/pdfbates"

uninstall:
	rm -f "$(BINDIR)/pdfbates"

test:
	bats tests/pdfbates.bats

hooks:
	bash hooks/install.sh
