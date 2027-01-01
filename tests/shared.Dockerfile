FROM alpine:3.22 AS check
COPY README.md /shared
COPY tests/worker/Dockerfile /worker
FROM scratch
