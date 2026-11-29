FROM ruby:3.4-slim

ARG GEM_DEBT_SCANNER_REF=main
ENV BUNDLE_GEMFILE=/opt/parrot/image/Gemfile \
    GEM_DEBT_SCANNER_REF=${GEM_DEBT_SCANNER_REF}

# git is needed by the scanners (tracked files, base commit worktree) and by
# Bundler to fetch the scanner gems. The workspace is mounted from the host and
# owned by another user, so Git must trust it.
RUN apt-get update \
 && apt-get install -y --no-install-recommends git \
 && rm -rf /var/lib/apt/lists/* \
 && git config --system --add safe.directory '*'

WORKDIR /opt/parrot
COPY . .
RUN bundle install

ENTRYPOINT ["bundle", "exec", "parrot"]
CMD ["--help"]
