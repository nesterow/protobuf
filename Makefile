.PHONY: all build proto_gen clean test

C3C ?= c3c

all: build

build:
	$(C3C) build protobuf

proto_gen:
	$(C3C) build proto_gen

test:
	$(C3C) test protobuf

clean:
	rm -rf build bin
