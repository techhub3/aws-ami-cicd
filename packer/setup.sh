#!/bin/bash
set -euxo pipefail

dnf update -y
dnf install -y httpd php php-fpm

systemctl enable httpd.service php-fpm.service
