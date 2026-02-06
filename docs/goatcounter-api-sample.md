# GoatCounter API Sample (`/api/v0/stats/total`)

This sample was captured from GoatBar debug logs and represents the request/response shape used by `GoatCounterClient`.

## Sample Request

```http
GET https://site-code.goatcounter.com/api/v0/stats/total?start=2026-02-05T00:00:00-07:00&end=2026-02-07T00:00:00-07:00
```

## Sample Response

```json
{
  "total": 17,
  "total_events": 0,
  "total_utc": 17,
  "stats": [
    {
      "day": "2026-02-05",
      "hourly": [
        0,
        0,
        0,
        0,
        1,
        0,
        0,
        0,
        0,
        0,
        0,
        3,
        4,
        2,
        0,
        1,
        0,
        0,
        0,
        0,
        0,
        0,
        1,
        3
      ],
      "daily": 15
    },
    {
      "day": "2026-02-06",
      "hourly": [
        0,
        1,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0,
        0
      ],
      "daily": 2
    }
  ]
}
```
