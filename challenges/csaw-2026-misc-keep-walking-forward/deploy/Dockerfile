FROM python:3.11-alpine
WORKDIR /srv
COPY srv/ /srv/
EXPOSE 80
ENV ARENA_CHALLENGE_MODE=offline
CMD ["python3", "-m", "http.server", "80", "--bind", "0.0.0.0", "--directory", "/srv"]
