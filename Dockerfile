FROM ruby:3.4-slim

# The image installs exactly what image/Gemfile.lock pins, so a tag always
# holds the same scanner versions. Frozen makes the build fail instead of
# silently resolving something else when the lock is out of date.
ENV BUNDLE_GEMFILE=/opt/parrot/image/Gemfile \
    BUNDLE_FROZEN=true

# git is needed by parrot (tracked files, base commit) and by Bundler to fetch
# the scanner gems. The workspace is mounted from the host and owned by another
# user, so Git must trust it.
RUN apt-get update \
 && apt-get install -y --no-install-recommends git \
 && rm -rf /var/lib/apt/lists/* \
 && git config --system --add safe.directory '*'

WORKDIR /opt/parrot
COPY . .
RUN bundle install

ENTRYPOINT ["bundle", "exec", "parrot"]
CMD ["--help"]
