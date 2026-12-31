# Fã Pago 64

Simulador satírico de criadora de conteúdo, em 3D low-poly, para jogar no navegador. São 30 dias para equilibrar dinheiro, fãs, energia e saúde mental.

Jogar: https://joaobaptista.github.io/fa-pago-64/

Todo o jogo está em `index.html`, sem etapa de build. Usa three.js por CDN e um ranking no Supabase.

## Rodar no computador

```
python3 -m http.server 8000
```

Depois abra http://localhost:8000.

## Publicar no GitHub Pages

1. Em Settings > General > Danger Zone, mude o repositório para público (no plano gratuito, o Pages exige isso).
2. Em Settings > Pages, escolha "Deploy from a branch", branch `main`, pasta `/ (root)`, e salve.

## Ranking

O esquema está em `supabase/ranking.sql` e `supabase/desafio_semanal.sql`, nessa ordem. O navegador só lê as colunas públicas e só grava pela função `enviar_pontuacao`, que valida os números e calcula os pontos no servidor. Como a partida roda no navegador, ainda é possível enviar um resultado inventado dentro dos limites aceitos.

Para apagar um registro, use as tabelas `ranking` e `ranking_semana` no painel do Supabase.
