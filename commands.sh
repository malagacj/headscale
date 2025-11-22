docker exec headscale headscale users create k3s

docker exec headscale headscale users list

docker exec headscale headscale preauthkeys create --reusable --user 1

docker exec headscale headscale users destroy --name k3s

docker exec headscale headscale nodes list
