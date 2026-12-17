FROM ctfmix-repair/uniflag-bi0sctf-2024-pwn-ezv8-revenge:latest
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["/bin/sh", "-c", "./ynetd -p 5555 \"timeout 30 ./run.sh\""]
