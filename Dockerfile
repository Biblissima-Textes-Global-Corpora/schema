# The documentation website as a tiny static container (for a home server, e.g. hexos).
#   docker build -t biblissima-docs .
#   docker run -p 8080:80 biblissima-docs
FROM python:3.12-slim AS build
WORKDIR /src
RUN pip install --no-cache-dir pyyaml lxml saxonche
COPY . .
RUN python scripts/build.py && python scripts/make_site.py

FROM nginx:alpine
COPY --from=build /src/_site /usr/share/nginx/html
EXPOSE 80
