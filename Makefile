BINARY := aclserver

.PHONY: build test generate
generate:
	go generate ./...

build: generate
	go build -o bin/$(BINARY) ./cmd/aclserver

test:
	go test ./...

docker:
	docker build -t <org>/lakefs-acl-server:dev .
