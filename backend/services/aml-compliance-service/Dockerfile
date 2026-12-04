FROM ruby:3.3-slim AS builder
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential librdkafka-dev pkg-config curl \
    && rm -rf /var/lib/apt/lists/*
COPY Gemfile ./
RUN bundle install --jobs 4
COPY . .
RUN bundle exec rspec

FROM ruby:3.3-slim
WORKDIR /app
RUN apt-get update && apt-get install -y --no-install-recommends \
    librdkafka1 curl \
    && rm -rf /var/lib/apt/lists/*
COPY --from=builder /usr/local/bundle /usr/local/bundle
COPY --from=builder /app /app
ENV RACK_ENV=production
EXPOSE 8095
CMD ["bundle", "exec", "puma", "-C", "puma.rb"]
