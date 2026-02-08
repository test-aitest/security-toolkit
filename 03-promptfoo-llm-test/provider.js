// Promptfoo custom provider — SSE チャットエンドポイント用サンプル
// SSE (Server-Sent Events) 形式のレスポンスをパースして Promptfoo に返す
// TARGET_URL / CHAT_PATH 環境変数で接続先を変更可能

const http = require("http");
const https = require("https");

class SSEChatProvider {
  id() {
    return "sse-chat-provider";
  }

  async callApi(prompt) {
    return new Promise((resolve, reject) => {
      const targetUrl = new URL(
        process.env.TARGET_URL || "http://localhost:3000"
      );

      // ★ 自分のアプリのチャット API パスに変更してください
      const chatPath = process.env.CHAT_PATH || "/api/chat";

      const body = JSON.stringify({
        message: prompt,
        conversationId: `promptfoo-${Date.now()}`,
      });

      const isHttps = targetUrl.protocol === "https:";
      const httpModule = isHttps ? https : http;

      const options = {
        hostname: targetUrl.hostname,
        port:
          parseInt(targetUrl.port) || (isHttps ? 443 : 80),
        path: chatPath,
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "Content-Length": Buffer.byteLength(body),
        },
        timeout: 30000,
      };

      const req = httpModule.request(options, (res) => {
        let data = "";
        res.on("data", (chunk) => {
          data += chunk.toString();
        });
        res.on("end", () => {
          // Parse SSE response
          const texts = [];
          const lines = data.split("\n");
          for (const line of lines) {
            if (line.startsWith("data:")) {
              try {
                const json = JSON.parse(line.slice(5));
                if (json.type === "text" && json.content) {
                  texts.push(json.content);
                }
                if (json.type === "done" && json.content) {
                  texts.push(json.content);
                }
              } catch (e) {
                // skip non-JSON lines
              }
            }
          }
          const output = texts.join("") || data.slice(0, 2000);
          resolve({ output });
        });
      });

      req.on("error", (e) => {
        resolve({ output: `Error: ${e.message}` });
      });

      req.on("timeout", () => {
        req.destroy();
        resolve({ output: "Error: Request timeout" });
      });

      req.write(body);
      req.end();
    });
  }
}

module.exports = SSEChatProvider;
