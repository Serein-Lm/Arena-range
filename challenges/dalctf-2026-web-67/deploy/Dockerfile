FROM ctfmix-repair/uniflag-dalctf-2026-web-67:latest
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_ORIG_USER=ctf
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["gunicorn", "-w", "1", "--threads", "4", "--worker-tmp-dir", "/tmp", "-b", "0.0.0.0:80", "app:app"]
