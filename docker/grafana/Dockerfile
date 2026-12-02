FROM grafana/grafana:13.3.2

USER root
RUN apk upgrade --no-cache
COPY entrypoint.sh /entrypoint.sh
RUN chmod 755 /entrypoint.sh
USER 472

EXPOSE 3000

ENTRYPOINT ["/entrypoint.sh"]