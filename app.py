import os

from flask import Flask, jsonify

app = Flask(__name__)


@app.route("/")
def home():
    return jsonify({
        "application": "DevSecOps Training API",
        "status": "running",
        "security": "enabled"
    })


@app.route("/version")
def version():
    return jsonify({"version": os.environ.get("APP_VERSION", "1.0.0")}), 200


@app.route("/health")
def health():
    return jsonify({"status": "healthy"}), 200


if __name__ == "__main__":
    # Bind to all interfaces only inside the container (Dockerfile sets APP_HOST);
    # a local run stays on 127.0.0.1.
    app.run(host=os.environ.get("APP_HOST", "127.0.0.1"), port=5000)
