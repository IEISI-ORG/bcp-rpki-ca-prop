.PHONY: all build

all: build

# mmark -> xml, xml2rfc -> txt/html, then idnits; see scripts/build.sh
build:
	./scripts/build.sh
