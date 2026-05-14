# Custom Atlantis image with tflocal + awslocal baked in.
FROM ghcr.io/runatlantis/atlantis:v0.31.0

USER root

RUN apk upgrade --no-cache \
 && apk add --no-cache python3 py3-pip expat ca-certificates curl bash \
 && PIP_BREAK_SYSTEM_PACKAGES=1 pip install --no-cache-dir \
      terraform-local awscli-local awscli \
 && tflocal --version

USER atlantis
