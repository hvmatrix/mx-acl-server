FROM golang:1.22 AS build
WORKDIR /src
COPY . .
RUN go mod download
RUN go build -o /out/aclserver ./cmd/aclserver

FROM gcr.io/distroless/base-debian12
COPY --from=build /out/aclserver /usr/local/bin/aclserver
EXPOSE 8001
ENTRYPOINT ["/usr/local/bin/aclserver", "run"]
