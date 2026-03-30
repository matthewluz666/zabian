from openai import OpenAI

client = OpenAI(
    api_key="xai-jd369NrFLbq1lMkeX0CGZYmigeGN9ps1kTnJ6LOwZj4a6Fz0paMT8HyssRFsBapKDNjq9R1Q3uWauleg",
    base_url="https://api.x.ai/v1"
)

response = client.chat.completions.create(
    model="grok-4-1-fast-non-reasoning",
    messages=[{"role": "user", "content": "Say hello from my Zabian backend!"}]
)

print(response.choices[0].message.content)