# Stage 1: Build the frontend SPA
FROM node:22.23.2-trixie-slim@sha256:c5849ff9c9ebcd66615412f0b548ca5b8ecaef84003dc9ac2e077ebe46aaa3f6 AS frontend

WORKDIR /app

COPY frontend/package.json frontend/package-lock.json ./
COPY frontend/svelte.config.js ./
COPY frontend/.npmrc ./
RUN npm ci

COPY frontend/ ./

ARG VITE_API_URL=
ENV VITE_API_URL=${VITE_API_URL}

RUN npm run build

# Stage 2: Build the Elixir release
FROM hexpm/elixir:1.20.2-erlang-29.0.4-debian-trixie-20260713-slim@sha256:5a4f24baf7f8963e4e03d0f63bf7d0e44babd1891ce9415b68e4c61846aab7b2 AS builder

RUN apt-get update -y && apt-get install -y build-essential git && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

WORKDIR /app

ENV MIX_ENV=prod

RUN mix local.hex --force && mix local.rebar --force

COPY backend/mix.exs backend/mix.lock ./
RUN mix deps.get --only $MIX_ENV
RUN mkdir config
COPY backend/config/config.exs backend/config/prod.exs backend/config/runtime.exs config/
RUN mix deps.compile

COPY backend/lib lib/
COPY backend/priv priv/
COPY --from=frontend /app/build priv/static/

RUN mix compile
RUN mix release

# Stage 3: Production runner
FROM debian:trixie-slim@sha256:8aa5a7bf5a1955bddbe7d74fcdd0b91ab30e74362a8b73af672b0481b35b44a0 AS runner

ARG VITE_API_URL=

RUN apt-get update -y && \
    apt-get install -y libstdc++6 openssl libncurses6 locales ca-certificates && \
    apt-get clean && rm -rf /var/lib/apt/lists/*

RUN sed -i '/en_US.UTF-8/s/^# //g' /etc/locale.gen && locale-gen

ENV LANG=en_US.UTF-8
ENV LANGUAGE=en_US:en
ENV LC_ALL=en_US.UTF-8
ENV VITE_API_URL=${VITE_API_URL}

WORKDIR /app

RUN useradd --create-home app
USER app

COPY --from=builder --chown=app:app /app/_build/prod/rel/template_app ./

EXPOSE 4000

ENV PHX_SERVER=true

CMD ["bin/template_app", "start"]
