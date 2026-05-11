.PHONY: all run clean

C3C ?= c3c
GO ?= go

all: build-c3 build-go

build-c3:
	cd .. && $(C3C) build example

build-go:
	$(GO) build -o go_example main.go

run: all
	@echo "--- Step 1: C3 encodes, Go decodes ---"
	rm -f *.bin
	../bin/example
	./go_example
	@echo ""
	@echo "--- Step 2: Go encodes, C3 decodes ---"
	# C3 needs to run again to read what Go wrote
	../bin/example

clean:
	rm -f go_example *.bin
