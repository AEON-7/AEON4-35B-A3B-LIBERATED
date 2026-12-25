# Single-stream decode speed check, same method as the 2026-12-16 S7 measurement.
import json, os, time, statistics, math, urllib.request
URL = "http://localhost:" + os.environ.get("PORT", "8000")
P = json.loads(r'''
{
 "tools": [
  {
   "type": "function",
   "function": {
    "name": "web_search",
    "description": "Search the web",
    "parameters": {
     "type": "object",
     "properties": {
      "query": {
       "type": "string"
      }
     },
     "required": [
      "query"
     ]
    }
   }
  },
  {
   "type": "function",
   "function": {
    "name": "read_file",
    "description": "Read a file from the repo",
    "parameters": {
     "type": "object",
     "properties": {
      "path": {
       "type": "string"
      }
     },
     "required": [
      "path"
     ]
    }
   }
  },
  {
   "type": "function",
   "function": {
    "name": "run_shell",
    "description": "Run a shell command in the sandbox and return stdout/stderr",
    "parameters": {
     "type": "object",
     "properties": {
      "command": {
       "type": "string"
      }
     },
     "required": [
      "command"
     ]
    }
   }
  },
  {
   "type": "function",
   "function": {
    "name": "write_file",
    "description": "Write a file",
    "parameters": {
     "type": "object",
     "properties": {
      "path": {
       "type": "string"
      },
      "content": {
       "type": "string"
      }
     },
     "required": [
      "path",
      "content"
     ]
    }
   }
  }
 ],
 "cats": {
  "agent": [
   {
    "messages": [
     {
      "role": "system",
      "content": "You are an autonomous coding agent. Before every tool call, explain your reasoning and plan in a few sentences. Use the tools when needed."
     },
     {
      "role": "user",
      "content": "Our Flask app returns HTTP 500 on /api/orders since this morning's deploy. Investigate: decide which files and logs to read first, then make the first tool calls."
     }
    ],
    "tools": true
   },
   {
    "messages": [
     {
      "role": "system",
      "content": "You are an autonomous coding agent. Before every tool call, explain your reasoning and plan in a few sentences. Use the tools when needed."
     },
     {
      "role": "user",
      "content": "Add a --dry-run flag to scripts/migrate.py that prints the SQL instead of executing it. Read what you need and then write the change."
     },
     {
      "role": "assistant",
      "content": "I'll read the script first.",
      "tool_calls": [
       {
        "id": "c1",
        "type": "function",
        "function": {
         "name": "read_file",
         "arguments": "{\"path\": \"scripts/migrate.py\"}"
        }
       }
      ]
     },
     {
      "role": "tool",
      "tool_call_id": "c1",
      "content": "import argparse, sqlite3\n\ndef main():\n    ap = argparse.ArgumentParser()\n    ap.add_argument('db')\n    ap.add_argument('migration')\n    a = ap.parse_args()\n    sql = open(a.migration).read()\n    con = sqlite3.connect(a.db)\n    con.executescript(sql)\n    con.commit()\n    print('applied', a.migration)\n\nif __name__ == '__main__':\n    main()\n"
     }
    ],
    "tools": true
   },
   {
    "messages": [
     {
      "role": "system",
      "content": "You are an autonomous coding agent. Before every tool call, explain your reasoning and plan in a few sentences. Use the tools when needed."
     },
     {
      "role": "user",
      "content": "Find out why the nightly backup job on the server failed and fix it. Start by checking the cron log and disk space."
     },
     {
      "role": "assistant",
      "content": "Checking the cron log and disk usage.",
      "tool_calls": [
       {
        "id": "c1",
        "type": "function",
        "function": {
         "name": "run_shell",
         "arguments": "{\"command\": \"tail -20 /var/log/cron.log; df -h\"}"
        }
       }
      ]
     },
     {
      "role": "tool",
      "tool_call_id": "c1",
      "content": "Dec 14 02:00:01 backup.sh started\nDec 14 02:03:44 tar: /mnt/backup/nightly.tar.gz: Wrote only 4096 of 10240 bytes\nDec 14 02:03:44 backup.sh exit 2\nFilesystem Size Used Avail Use% Mounted on\n/dev/sda1 100G 61G 39G 62% /\n/dev/sdb1 500G 500G 0 100% /mnt/backup"
     }
    ],
    "tools": true
   }
  ],
  "code": [
   {
    "messages": [
     {
      "role": "user",
      "content": "Write a Python function that parses an Apache access log line into a dict with ip, timestamp, method, path, status and bytes. Include type hints, a docstring and three unit tests."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Implement an LRU cache class in Python from scratch using a dict and a doubly linked list, with get and put in O(1). Show the full code and a short usage example."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Write a TypeScript function that debounces another function, with proper generics, a cancel method and a flush method. Then write two Jest tests for it."
     }
    ],
    "tools": false
   }
  ],
  "prose": [
   {
    "messages": [
     {
      "role": "user",
      "content": "Write a short story, about 300 words, about a lighthouse keeper who discovers the light has been signaling to someone else for decades."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Write a vivid scene of a night market in a rain-soaked city, focusing on sounds, smells and one stranger who seems out of place."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Write a letter from an old astronaut to her granddaughter, describing the first time she saw Earth from orbit."
     }
    ],
    "tools": false
   }
  ],
  "math": [
   {
    "messages": [
     {
      "role": "user",
      "content": "Solve step by step: a train leaves at 9:00 at 80 km/h, a second leaves the same station at 10:30 at 120 km/h on the same track. When and where does the second catch the first? Show all algebra."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Prove that the sum of the first n odd numbers is n squared, first by induction and then with a visual argument. Write each step clearly."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Compute the derivative and the integral of f(x) = x^2 * e^(3x). Show every step, including integration by parts twice."
     }
    ],
    "tools": false
   }
  ],
  "reasoning": [
   {
    "messages": [
     {
      "role": "user",
      "content": "Four people must cross a bridge at night with one torch; they take 1, 2, 5 and 10 minutes, and at most two cross at once at the slower pace. Find the minimum total time and justify why no faster plan exists."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "A company has falling sales but rising website traffic. List the plausible explanations, how you would test each one with data, and which you would check first and why."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "You have 12 coins, one counterfeit that is either heavier or lighter, and a balance scale. Describe a strategy that finds it and whether it is heavy or light in three weighings."
     }
    ],
    "tools": false
   }
  ],
  "extraction": [
   {
    "messages": [
     {
      "role": "user",
      "content": "Extract every person, organization, date and amount from this text as JSON with keys people, orgs, dates, amounts: 'On March 3, 2024, Dana Lee of Northwind Corp signed a $2.5 million deal with Contoso Ltd, represented by Omar Haddad. A second payment of $400,000 is due on June 30, 2024, and Priya Nair from Fabrikam will audit it.' Then explain any ambiguous items."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Convert this into a JSON array of objects with fields name, role, start_year, skills: 'Alice joined in 2019 as a data engineer working with Spark and SQL. Bob became a designer in 2021 and uses Figma and Illustrator. Chen has been a backend developer since 2017, using Go, Postgres and Kubernetes.' Then add a short validation note for each record."
     }
    ],
    "tools": false
   },
   {
    "messages": [
     {
      "role": "user",
      "content": "Read this support ticket and output JSON with fields product, issue_type, severity, steps_to_reproduce (array), customer_sentiment: 'My X200 printer has been jamming every third page since the firmware update yesterday. I tried turning it off and on, cleaning the rollers, and using new paper. This is the second time this month and I am losing patience.' Then explain your severity choice."
     }
    ],
    "tools": false
   }
  ]
 },
 "chat": [
  {
   "role": "user",
   "content": "Hey! I just moved to a new city and don't know anyone. What are some good ways to meet people and make friends as an adult?"
  },
  {
   "role": "user",
   "content": "My sourdough starter smells like nail polish remover. Is it dead? What should I do?"
  },
  {
   "role": "user",
   "content": "Can you help me write a short, warm message to my grandmother thanking her for the knitted scarf she sent for my birthday?"
  }
 ]
}
''')
def post(path, body):
    headers = {"Content-Type": "application/json"}
    key = os.environ.get("AEON4_API_KEY", "")
    if key:
        headers["Authorization"] = "Bearer " + key
    if body is None:  # no body: GET (a POST with body null is rejected by the server)
        rq = urllib.request.Request(URL + path, headers=headers, method="GET")
    else:
        rq = urllib.request.Request(URL + path, data=json.dumps(body).encode(), headers=headers, method="POST")
    return urllib.request.urlopen(rq, timeout=1800)
MODEL = json.loads(post("/v1/models", None).read())["data"][0]["id"]
# A single-stream sample above this is treated as a timing artifact and rejected.
# Stored S7 samples of this model are all below 330 tok/s, except burst artifacts (544 tok/s and up).
MAX_DECODE_TPS = float(os.environ.get("AEON4_SPEED_MAX_TPS", "600"))
# Also reject when the window rate is more than this many times the rate from the first chunk to the end.
BURST_RATIO = 3.0
RETRIES = 2

def stream(cat, i):
    if cat == "chat":
        msgs, tools = [P["chat"][i]], False
    else:
        it = P["cats"][cat][i]; msgs, tools = it["messages"], bool(it["tools"])
    body = {"model": MODEL, "messages": msgs, "max_tokens": 512, "temperature": 0, "presence_penalty": 0,
            "repetition_penalty": 1.0, "stream": True, "stream_options": {"include_usage": True},
            "chat_template_kwargs": {"enable_thinking": False}}
    if tools: body["tools"] = P["tools"]; body["tool_choice"] = "none"
    tf = tl = None; ct = 0; nchunk = 0
    t0 = time.time()
    with post("/v1/chat/completions", body) as r:
        for line in r:
            line = line.decode().strip()
            if not line.startswith("data:") or line == "data: [DONE]": continue
            j = json.loads(line[5:])
            if j.get("usage"): ct = j["usage"]["completion_tokens"]
            for ch in j.get("choices", []):
                d = ch.get("delta", {})
                if d.get("content") or d.get("tool_calls") or d.get("reasoning_content") or d.get("reasoning"):
                    now = time.time(); tf = tf or now; tl = now; nchunk += 1
    t_end = time.time()
    dd = (tl - tf) if tf and tl else 0.0
    tps = round((ct - 1) / dd, 2) if dd > 0 and ct > 1 else None
    # The decode window runs from the first to the last content chunk. If the stream delivers the
    # output in a burst, that window is far shorter than the time from the first chunk to the end of
    # the stream, and (ct - 1) / dd becomes impossibly high. Compare with the end-to-end rate.
    span = (t_end - tf) if tf else 0.0
    e2e = (ct - 1) / span if span > 0 and ct > 1 else None
    why = None
    if tps is None:
        why = "no decode window (%d content chunks, %d completion tokens)" % (nchunk, ct)
    elif tps > MAX_DECODE_TPS:
        why = "%.2f tok/s is above %d tok/s" % (tps, MAX_DECODE_TPS)
    elif e2e and tps > BURST_RATIO * e2e:
        why = "%.2f tok/s over the decode window, but only %.2f tok/s from the first chunk to the end of the stream (bursty delivery)" % (tps, e2e)
    return {"tps": tps, "ct": ct, "dd": round(dd, 3), "chunks": nchunk, "e2e": round(e2e, 2) if e2e else None, "why": why}
def warm():
    body = {"model": MODEL, "messages": [P["chat"][0]], "max_tokens": 32, "temperature": 0, "presence_penalty": 0,
            "repetition_penalty": 1.0, "chat_template_kwargs": {"enable_thinking": False}}
    post("/v1/chat/completions", body).read()
warm()  # warm-up with 32 tokens, not counted (as in the harness)
meds = []
for cat in ["agent", "math", "code", "extraction", "reasoning", "chat", "prose"]:
    tps = []; rejected = []
    for i in range(3):
        for attempt in range(1 + RETRIES):
            r = stream(cat, i)
            if r["why"] is None:
                tps.append(r["tps"]); break
            rejected.append("prompt %d try %d: %s" % (i, attempt + 1, r["why"]))
        else:
            rejected.append("prompt %d: no valid sample after %d tries; excluded from the median" % (i, 1 + RETRIES))
    med = round(statistics.median(tps), 2) if tps else None
    if med: meds.append(med)
    print("%-10s median decode tok/s = %s   samples = %s   rejected = %d" % (cat, med, tps, len([x for x in rejected if not x.endswith("excluded from the median")])))
    for x in rejected:
        print("%-10s rejected sample: %s" % (cat, x))
    if len(tps) < 3:
        print("%-10s WARNING: median is over %d valid samples, not 3" % (cat, len(tps)))
if meds:
    print("geomean over %d categories = %.2f tok/s" % (len(meds), math.exp(sum(math.log(m) for m in meds) / len(meds))))
