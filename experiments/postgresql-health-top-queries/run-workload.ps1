# Runs one "app day" against labdb with pgbench inside the postgres container.
#   .\run-workload.ps1 -Seconds 300 -Clients 4
param([int]$Seconds = 300, [int]$Clients = 4)
$wl = Join-Path $PSScriptRoot 'workload'
docker exec pglab-postgres rm -rf /tmp/wl | Out-Null
docker cp $wl pglab-postgres:/tmp/wl | Out-Null
docker exec pglab-postgres pgbench -U postgres -d labdb -n -c $Clients -j 2 -T $Seconds -P 60 `
    -f /tmp/wl/book_card.sql@60 -f /tmp/wl/next_hold.sql@25 -f /tmp/wl/member_page.sql@20 `
    -f /tmp/wl/renew.sql@15 -f /tmp/wl/shelf_count.sql@10 -f /tmp/wl/genre_report.sql@1
