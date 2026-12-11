# ЛР4

- Оставлен вариант 1, восстановлены исходные файлы шаблона.
- Удалены файлы локального Kubernetes-деплоя.
- В Compose заданы имена и теги четырёх образов приложения.
- Создан аккаунт Docker Hub `alyoks1`, локально выполнена команда сборки.
- Проверен запрос списка рейсов, четыре образа с тегом `v1` опубликованы в Docker Hub.
- Подготовлен общий Helm chart для четырёх сервисов. Ingress включён у Gateway.
- Проверены Helm-шаблоны всех четырёх сервисов.
- Подготовлены манифест PostgreSQL и создание Secret для трёх баз.
- В Yandex Cloud созданы два рабочих узла, PostgreSQL запущен.
- В `test` развёрнуты четыре Helm-релиза. Через port-forward проверены Gateway и список рейсов.

## Команды из корня проекта

```bash
export DOCKERHUB_USERNAME=alyoks1
export IMAGE_TAG=v1
docker compose config --images
docker compose build
docker login -u alyoks1
docker compose push gateway-service flight-service ticket-service bonus-service
```

```bash
for service in gateway flight-service ticket-service bonus-service; do
  helm lint helm/service -f "helm/values/$service.yaml"
  helm template "$service" helm/service -f "helm/values/$service.yaml"
done
bash -n k8s/create-db-secret.sh
```

```bash
kubectl describe pvc data-postgres-0 -n test
```

```bash
for service in flight-service ticket-service bonus-service gateway; do
  helm upgrade --install "$service" ./helm/service -n test -f "helm/values/$service.yaml" --wait --timeout 5m || break
done
helm list -n test
kubectl port-forward -n test svc/gateway 8080:8080
# В другом терминале
curl -i 'http://localhost:8080/api/v1/flights?page=1&size=10'
```
