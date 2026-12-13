from flask import Flask, jsonify

app = Flask(__name__)

APP_VERSION = "1.0.0"


@app.get("/")
def home():
    return "<h1>DevOps Demo Application</h1><p>The Flask application is running.</p>"


@app.get("/health")
def health():
    return jsonify(status="healthy"), 200


@app.get("/version")
def version():
    return jsonify(version=APP_VERSION), 200


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=False)
