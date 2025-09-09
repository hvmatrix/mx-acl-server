# Build stage
FROM golang:1.24-alpine AS builder


# Added after setting ACL server Patch repositories in *builder stage*
RUN sed -i 's|https://dl-cdn.alpinelinux.org/alpine/|http://dl-4.alpinelinux.org/alpine/|g' /etc/apk/repositories \
    && apk update && apk add --no-cache ca-certificates git curl \
    && update-ca-certificates


# Install build dependencies
RUN apk add --no-cache git

# Set working directory
WORKDIR /build

# Copy go mod files from root context (these will be at the root of the build context)
COPY go.mod go.sum ./
COPY go.work go.work.sum ./

# Copy source code
COPY . .

# Download dependencies
RUN go mod download

# Generate API code first
RUN go generate ./pkg/api/apigen

# Build the ACL server binary
WORKDIR /build/contrib/auth/acl
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-w -s" -o aclserver ./cmd/acl

# Final stage
FROM alpine:3.19

# Install ca-certificates for HTTPS and curl for health checks
### Added this line after seeing issues with downloading certs in alpine:3.18 and after activating acl server
# RUN sed -i 's|https://dl-cdn.alpinelinux.org/alpine/|http://dl-4.alpinelinux.org/alpine/|g' /etc/apk/repositories \
#     && apk --no-cache add ca-certificates curl \
#     && update-ca-certificates
# RUN apk --no-cache add ca-certificates curl && update-ca-certificates
# RUN apk --no-cache add ca-certificates curl && update-ca-certificates
RUN echo "http://mirror.leaseweb.com/alpine/v3.19/main" > /etc/apk/repositories \
    && echo "http://mirror.leaseweb.com/alpine/v3.19/community" >> /etc/apk/repositories \
    && apk update \
    && apk --no-cache add ca-certificates curl \
    && update-ca-certificates

# Create non-root user
RUN addgroup -g 1001 -S aclserver && \
    adduser -u 1001 -S aclserver -G aclserver

# Set working directory
WORKDIR /app

# Copy binary from builder stage
COPY --from=builder /build/contrib/auth/acl/aclserver /app/aclserver

# Change ownership to non-root user
RUN chown -R aclserver:aclserver /app

# Switch to non-root user
USER aclserver

# Expose port
EXPOSE 8001

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:8001/_health || exit 1

# Set entrypoint
ENTRYPOINT ["/app/aclserver"]
CMD ["run"]
