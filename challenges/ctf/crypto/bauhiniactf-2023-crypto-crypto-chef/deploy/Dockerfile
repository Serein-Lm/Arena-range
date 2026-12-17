FROM code-agi-sg-docker-registry.ap-southeast-1.cr.aliyuncs.com/eflops/ctf-archive:ca-bauhiniactf-2023-crypto-crypto-chef
USER root
COPY arena-dynflag-entrypoint.sh /usr/local/bin/arena-dynflag-entrypoint.sh
COPY arena-flag-paths /etc/arena-flag-paths
COPY arena-flag-envkeys /etc/arena-flag-envkeys
RUN chmod 0755 /usr/local/bin/arena-dynflag-entrypoint.sh
ENV ARENA_DYNAMIC_FLAG=1
ENTRYPOINT ["/usr/local/bin/arena-dynflag-entrypoint.sh"]
CMD ["socat", "TCP-LISTEN:9999,fork,reuseaddr", "EXEC:python3 /app/chall.py,stderr"]
