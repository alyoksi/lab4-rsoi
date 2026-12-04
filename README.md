# Лабораторная работа #4

![GitHub Classroom Workflow](../../workflows/GitHub%20Classroom%20Workflow/badge.svg?branch=master)

## Deploy to Cloud

### Формулировка

На базе [Лабораторной работы #2](https://github.com/bmstu-rsoi/lab2-template) выполнить деплой приложения в managed
кластер k8s.

### Требования

1. Скопировать исходный код из ЛР #2 в проект.
2. Развернуть руками свой Managed Kubernetes Cluster, настроить Ingress Controller (для публикации сервисов наружу можно
   использовать _только_ Ingress).
4. Собрать и опубликовать образы docker в [Docker Registry](https://hub.docker.com/).
5. Описать манифесты для деплоя в виде [helm charts](https://helm.sh/docs/topics/charts/), они должен быть универсальным
   для всех сервисов и отличаться лишь набором параметров запуска.
6. В кластере k8s можно использовать один физический instance базы, но каждый сервис должен работать только со своей
   виртуальной базой данных. Задеплоить базу в кластер можно руками, либо использовать уже готовый helm chart.
7. Код хранить на Github, для сборки использовать Github Actions.
8. Для автоматических прогонов тестов в файле [autograding.json](.github/classroom/autograding.json)
   и [classroom.yml](.github/workflows/classroom.yml) заменить `<variant>` на ваш вариант.
9. В [classroom.yml](.github/workflows/classroom.yml) дописать шаги:
    1. сборка приложения;
    2. сборка и публикация образа docker (можно использовать `docker compose build`, `docker compose push`);
    3. деплой каждого сервиса в кластер k8s.

### Пояснения

1. Т.к. развертывание полноценного кластера на виртуальным машинах очень сложный процесс, можно использовать Managed
Kubernetes Cluster, т.е. готовый кластер k8s, предоставляемый сторонней платформой, например:
   * [Digital Ocean](https://www.digitalocean.com/products/kubernetes/)
   * [Yandex Cloud](https://cloud.yandex.ru/services/managed-kubernetes)
   * [Google Kubernetes Engine](https://cloud.google.com/kubernetes-engine)
   * [AWS](https://aws.amazon.com/ru/eks/)

2. Платформ, которые предоставляют Kubernetes as a Service большое количество, вы можете сами исследовать рынок и выбрать
другого провайдера услуг. Большинство провайдеров имеют бесплатный триальный период или денежный грант.

3. Для создания кластера достаточно 2-3 worker ноды 2Gb, 1CPU.

4. Для проверки отказоустойчивости используется остановка и запуск контейнеров docker, это делает
   скрипт [test-script.sh](scripts/test-script.sh). Скрипт нужно запускать из корня проекта, т.к. он обращается к папке
   postman по вариантам.
   ```shell
   # запуск тестового сценария:
   # * <variant> – номер варианта (v1 | v2 | v3 | v4 )
   # * <deployment> – имя deployment в кластере k8s
   # * <namespace>    – namespace кластера, в котором развёрнуты сервисы (по умолчанию default)
   $ ./scripts/test-script.sh <variant> <deployment> <k8s namespace>
   ```

### Прием задания

1. При получении задания у вас создается fork этого репозитория для вашего пользователя.
2. После того как все тесты успешно завершатся, в Github Classroom на Dashboard будет отмечено успешное выполнение
   тестов.

### Варианты заданий

Распределение вариантов заданий аналогично [ЛР #2](https://github.com/bmstu-rsoi/lab2-template).

### Запуск варианта v1 в локальном Kubernetes

Команды выполняются из корня форка. Нужны Docker с Compose, k3d, kubectl,
Helm 3, OpenSSL и Newman. Пример использует порт 18080 и отдельный kubeconfig.

```bash
export KUBECONFIG="$(mktemp)"
k3d cluster create rsoi-lab4 --image rancher/k3s:v1.32.5-k3s1 \
  --port '127.0.0.1:18080:80@loadbalancer' \
  --kubeconfig-update-default=false --kubeconfig-switch-context=false --wait
k3d kubeconfig get rsoi-lab4 > "$KUBECONFIG"

export IMAGE_PREFIX=rsoi4- IMAGE_TAG=local NAMESPACE=test INGRESS_CLASS=traefik
docker compose build
docker save --platform linux/amd64 postgres:13 rsoi4-gateway:local \
  rsoi4-flight-service:local rsoi4-ticket-service:local rsoi4-bonus-service:local \
  | docker exec -i k3d-rsoi-lab4-server-0 ctr -n k8s.io images import --platform linux/amd64 -
./scripts/deploy.sh
curl -fsS 'http://127.0.0.1:18080/api/v1/flights?page=1&size=1'
BASE_URL=http://127.0.0.1:18080 ./scripts/test-script.sh v1 bonus-service test
```

Команда импорта рассчитана на amd64. Если базового образа PostgreSQL ещё нет
в Docker, перед импортом выполните `docker pull postgres:13`. Для новой сборки
с изменениями приложения используйте новый тег и импортируйте обновлённые образы.

### Настройки GitHub Actions для облака

Workflow собирает и тестирует приложение в pull request. При push в master
он также публикует четыре образа с тегом SHA коммита, разворачивает их в
namespace `test` и запускает Classroom через внешний адрес Gateway.

| Настройка репозитория | Значение |
|---|---|
| Variable `DOCKERHUB_USERNAME` | Аккаунт Docker Hub для четырёх публично доступных образов с префиксом `rsoi4-`. |
| Secret `DOCKERHUB_TOKEN` | Токен с правом публикации образов. |
| Secret `KUBECONFIG_B64` | Самодостаточный kubeconfig в base64 для доступа runner к managed-кластеру. |
| Variable `BASE_URL` | Внешний адрес Ingress со схемой, например `https://lab.example.org`, без `/api`. |
| Variable `INGRESS_CLASS` | Имя класса установленного контроллера. Можно пропустить, если в кластере назначен класс по умолчанию. |
| Variable `INGRESS_HOST` | Домен для маршрутизации по имени. Если значение пустое, правило принимает любой Host. |

В кластере должны быть Ingress Controller с внешним входом и StorageClass по
умолчанию для тома PostgreSQL. Скрипт деплоя создаёт namespace, Secret с
паролями, базу и четыре Helm-релиза. Secret с доступом к БД сохраняется
при повторных деплоях вместе с постоянным томом.
