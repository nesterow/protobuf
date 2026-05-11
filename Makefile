.PHONY: all build clean test

C3C ?= c3c

all: build

build:
	$(C3C) build protobuf

test:
	$(C3C) test protobuf

clean:
	rm -rf build bin
