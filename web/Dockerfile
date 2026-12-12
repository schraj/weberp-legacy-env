FROM axllent/mailpit:v1.29 AS mailpit

FROM webdevops/php-apache:8.3

# webERP's default mail route is PHP mail(), which runs /usr/sbin/sendmail (the image fixes that path in its
# php-fpm pool). Replace that command with the mail catcher's, so every message lands in Mailpit.
COPY --from=mailpit /mailpit /usr/local/bin/mailpit
RUN printf '#!/bin/sh\nexec /usr/local/bin/mailpit sendmail -S mail:1025 "$@"\n' > /usr/sbin/sendmail && chmod +x /usr/sbin/sendmail
COPY weberp.ini /usr/local/etc/php/conf.d/zz-weberp.ini

# libfaketime gives PHP a fixed clock (FAKETIME is set in compose.yml). It is preloaded into php-fpm only
# (php-fpm.d/20-faketime.sh), so Apache and the process supervisor keep the real clock.
RUN apt-get update \
 && apt-get install -y --no-install-recommends libfaketime \
 && rm -rf /var/lib/apt/lists/* \
 && ln -s "/usr/lib/$(uname -m)-linux-gnu/faketime" /usr/local/lib/faketime

COPY 30-weberp.sh /opt/docker/provision/entrypoint.d/30-weberp.sh
COPY 20-faketime.sh /opt/docker/bin/service.d/php-fpm.d/20-faketime.sh
COPY weberp-restore-files /usr/local/bin/weberp-restore-files
COPY phpdate /usr/local/bin/phpdate
RUN chmod +x /usr/local/bin/weberp-restore-files /usr/local/bin/phpdate
