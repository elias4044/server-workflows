FROM alpine:3.22
ARG REVISION
COPY Dockerfile /worker
RUN echo "$REVISION" > /revision
CMD ["sleep", "60"]
