FROM gcr.io/oss-fuzz-base/base-builder:v1@sha256:ef1a4280f887012c6ddd016b51e4452455902aacb2bb0f5d33ff03b9f17be0dd
RUN apt-get update && apt-get install -y autoconf tcl8.6-dev
COPY . $SRC/modules
WORKDIR $SRC/modules
COPY ./.clusterfuzzlite/build.sh $SRC/
