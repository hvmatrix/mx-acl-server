# separate-acl-server
This is repo which contains only implementation of acl-server which is separated from mx-lakefs-acl-server repo.

## Steps to build acl-server

Run following command

```
# Step 1: Generate required API code (CRITICAL)
Before generating API code check the required dependencies
go mod tidy
# This will clean up unused dependencies and fetch any missing ones.
make gen-code

# Step 2: Build the ACL server binary
cd contrib/auth/acl/cmd/acl
go build -o aclserver .

# Step 3: Verify the build succeeded
./aclserver --help

# Step 4: Create configuration
cd ../..  # Back to contrib/auth/acl/
cp config.example.yaml aclserver.yaml

# Step 5: Run the server
cd cmd/acl
./aclserver run --config aclserver.yaml
```



If you are facing any error
github.com/oapi-codegen/oapi-codegen/v2 v2.5.0

```
go: module github.com/deepmap/oapi-codegen is deprecated: use github.com/deepmap/oapi-codegen/v2 as major version v1 is no longer maintained. The upgrade path is smooth (see https://github.com/deepmap/oapi-codegen/releases/tag/v2.0.0 for more details) and only introduces a reduced set of dependencies, as well as future releases introducing a large number of enhancements and bug fixes
make: *** [Makefile:158: gen-api] Error 1
```

Change line no 11 and 80 in go.mod

```
##Replace line

github.com/deepmap/oapi-codegen v1.16.3
with this
github.com/oapi-codegen/oapi-codegen/v2 v2.5.0
```

Run following command:

```
# This will clean up unused dependencies and fetch any missing ones.
go mod tidy
#Run
make gen-code
```



if you are facing issue regarding postgresql database:

Run following command

```
sudo apt update
sudo apt install postgresql postgresql-contrib -y
sudo systemctl enable postgresql
sudo systemctl start postgresql
sudo systemctl status postgresql
sudo -u postgres psql
CREATE USER lakefs WITH PASSWORD 'lakefs';
CREATE DATABASE lakefs OWNER lakefs;
```

Also change aclserver.yaml

Write username: lakefs and password: lakefs

```
postgres:
    connection_string: "postgres://lakefs:lakefs@localhost:5432/aclserver?sslmode=disable"
```

and run command:

```
cd cmd/acl
./aclserver run --config aclserver.yaml
```





Changes made from scratch



go mod tidy used the

**Adds missing modules**:
 If your code imports a package that is not yet in `go.mod`, `go mod tidy` will add it.

**Removes unused modules**:
 If there are dependencies in your `go.mod` or `go.sum` that your project no longer uses, it removes them.

**Updates `go.sum`**:
 Ensures that `go.sum` (which keeps checksums of module versions for security and reproducibility) is consistent with the dependencies you actually use.

go get github.com/deepmap/oapi-codegen/v2@latest

if u are getting any file 
again go for

go mod tidy

and then

make generate

changes in serve.io



pkg/serve.go

*//go:generate go run github.com/deepmap/oapi-codegen/cmd/oapi-codegen@v1.5.6 -package apigen -generate "types,chi-server,spec" -templates ../../../pkg/api/tmpl -o ../apigen/authapi.gen.go ../../../api/authorization.yml*





github.com/oapi-codegen/oapi-codegen/v2 v2.5.0

```
make generate
go mod download github.com/oapi-codegen/oapi-codegen/v2
make generate
go mod tidy
make generate
go get github.com/oapi-codegen/oapi-codegen/v2/cmd/oapi-codegen
make generate
make build
```







