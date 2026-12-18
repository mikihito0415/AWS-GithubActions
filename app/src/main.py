"""検証用の最小API。

結合確認では、レスポンスの version がデプロイしたコミットSHAと一致することを確かめる。
"""

import os

from fastapi import FastAPI

APP_VERSION = os.getenv("APP_VERSION", "local")

app = FastAPI(title="sample-app")


@app.get("/")
def root() -> dict[str, str]:
    return {"message": "hello from ECS on Fargate", "version": APP_VERSION}


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}
