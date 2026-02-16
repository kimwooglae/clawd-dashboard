# Clawd Dashboard

OpenClaw 에이전트 비용/사용량 대시보드.

## 구조

```
data/           일별 집계 JSON
  index.json    날짜 목록 (manifest)
  YYYY-MM-DD.json  일별 데이터
scripts/        집계 스크립트
index.html      대시보드 (정적, GitHub Pages)
```

## 데이터 형식

```json
{
  "date": "2026-02-16",
  "totalCost": 12.34,
  "totalTokens": 1500000,
  "byAgent": {
    "arc": { "cost": 3.5, "tokens": 500000 },
    "bolt": { "cost": 2.1, "tokens": 300000 }
  },
  "byModel": {
    "claude-opus-4-6": { "cost": 10.0, "tokens": 1200000 },
    "grok-2": { "cost": 2.34, "tokens": 300000 }
  }
}
```

## 사용법

1. 집계: `bash scripts/aggregate-daily.sh [YYYY-MM-DD]`
2. Push: `git add data/ && git commit -m "update" && git push`
3. GitHub Pages에서 확인: https://kimwooglae.github.io/clawd-dashboard/
