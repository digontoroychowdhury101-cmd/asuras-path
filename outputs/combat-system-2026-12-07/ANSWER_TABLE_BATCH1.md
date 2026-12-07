# Defensive answer table (offline, real CombatRules)

Deflect window 100 ms, recovery 200 ms; dash i-frames 0-100 ms of 220; roll i-frames 40-240 ms of 360; tempo 1.4x.
Lead is how long before contact the answer was pressed. Free is how long after contact each side waits before it
may attack. Margin is attacker free minus defender free minus the defender's Jian light startup: above zero, the
counter lands before the attacker can act. Counter is that Jian light resolved for real against an attacker that
guards as soon as it may, with the damage it dealt. Boss and area rows have no attacker frame data here (n/a).

## Jian light 1 (ordinary light)

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 8.0 | 0.0 | 4.0 | 0.0 | 0 | 280 | 183 | -197 | Blocked 0.8 |
| held guard |  | Blocked | 0.8 | 12.0 | 8.0 | 0.0 | 0 | 180 | 183 | -97 | Blocked 0.8 |
| deflect | 150 | Blocked | 0.8 | 12.0 | 8.0 | 0.0 | 0 | 180 | 183 | -97 | Blocked 0.8 |
| deflect | 125 | Blocked | 0.8 | 12.0 | 8.0 | 0.0 | 0 | 180 | 183 | -97 | Blocked 0.8 |
| deflect | 100 | Deflected | 0.0 | 0.0 | 2.1 | 8.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 75 | Deflected | 0.0 | 0.0 | 2.1 | 8.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 50 | Deflected | 0.0 | 0.0 | 2.1 | 8.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 25 | Deflected | 0.0 | 0.0 | 2.1 | 8.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 0 | Deflected | 0.0 | 0.0 | 2.1 | 8.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| dash | 200 | Hit | 8.0 | 6.0 | 4.0 | 0.0 | 0 | 280 | 183 | -197 | Blocked 0.8 |
| dash | 150 | Hit | 8.0 | 6.0 | 4.0 | 0.0 | 0 | 280 | 183 | -197 | Blocked 0.8 |
| dash | 100 | Whiff | 0.0 | 6.0 | 0.0 | 0.0 | 0 | 32 | 183 | 51 | Blocked 0.8 |
| dash | 50 | Whiff | 0.0 | 6.0 | 0.0 | 0.0 | 0 | 82 | 183 | 1 | Blocked 0.8 |
| dash | 0 | Whiff | 0.0 | 6.0 | 0.0 | 0.0 | 0 | 132 | 183 | -49 | Blocked 0.8 |
| roll | 300 | Hit | 8.0 | 6.0 | 4.0 | 0.0 | 0 | 280 | 183 | -197 | Blocked 0.8 |
| roll | 250 | Hit | 8.0 | 6.0 | 4.0 | 0.0 | 0 | 280 | 183 | -197 | Blocked 0.8 |
| roll | 200 | Whiff | 0.0 | 6.0 | 0.0 | 0.0 | 0 | 16 | 183 | 67 | Blocked 0.8 |
| roll | 150 | Whiff | 0.0 | 6.0 | 0.0 | 0.0 | 0 | 66 | 183 | 17 | Blocked 0.8 |
| roll | 100 | Whiff | 0.0 | 6.0 | 0.0 | 0.0 | 0 | 116 | 183 | -33 | Blocked 0.8 |
| roll | 50 | Whiff | 0.0 | 6.0 | 0.0 | 0.0 | 0 | 166 | 183 | -83 | Blocked 0.8 |
| roll | 0 | Hit | 8.0 | 6.0 | 4.0 | 0.0 | 0 | 280 | 183 | -197 | Blocked 0.8 |

## Dao heavy (ordinary sweep)

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 22.0 | 0.0 | 14.3 | 0.0 | 0 | 480 | 383 | -197 | Blocked 0.8 |
| held guard |  | Blocked | 5.5 | 12.0 | 28.6 | 0.0 | 0 | 180 | 383 | 103 | Blocked 0.8 |
| deflect | 150 | Blocked | 5.5 | 12.0 | 28.6 | 0.0 | 0 | 180 | 383 | 103 | Blocked 0.8 |
| deflect | 125 | Blocked | 5.5 | 12.0 | 28.6 | 0.0 | 0 | 180 | 383 | 103 | Blocked 0.8 |
| deflect | 100 | Deflected | 0.0 | 0.0 | 7.4 | 19.7 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 75 | Deflected | 0.0 | 0.0 | 7.4 | 19.7 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 50 | Deflected | 0.0 | 0.0 | 7.4 | 19.7 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 25 | Deflected | 0.0 | 0.0 | 7.4 | 19.7 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 0 | Deflected | 0.0 | 0.0 | 7.4 | 19.7 | 15 | 0 | 320 | 220 | Hit 8.0 |
| dash | 200 | Hit | 22.0 | 6.0 | 14.3 | 0.0 | 0 | 480 | 383 | -197 | Blocked 0.8 |
| dash | 150 | Hit | 22.0 | 6.0 | 14.3 | 0.0 | 0 | 480 | 383 | -197 | Blocked 0.8 |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | 383 | 251 | CounterHit 10.0 |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | 383 | 201 | CounterHit 10.0 |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | 383 | 151 | CounterHit 10.0 |
| roll | 300 | Hit | 22.0 | 6.0 | 14.3 | 0.0 | 0 | 480 | 383 | -197 | Blocked 0.8 |
| roll | 250 | Hit | 22.0 | 6.0 | 14.3 | 0.0 | 0 | 480 | 383 | -197 | Blocked 0.8 |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | 383 | 267 | CounterHit 10.0 |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | 383 | 217 | CounterHit 10.0 |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | 383 | 167 | CounterHit 10.0 |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | 383 | 117 | CounterHit 10.0 |
| roll | 0 | Hit | 22.0 | 6.0 | 14.3 | 0.0 | 0 | 480 | 383 | -197 | Blocked 0.8 |

## Odachi heavy (slow sweep)

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 23.0 | 0.0 | 29.0 | 0.0 | 0 | 480 | 600 | 20 | Blocked 0.8 |
| held guard |  | Blocked | 2.3 | 12.0 | 58.1 | 0.0 | 0 | 180 | 600 | 320 | Blocked 0.8 |
| deflect | 150 | Blocked | 2.3 | 12.0 | 58.1 | 0.0 | 0 | 180 | 600 | 320 | Blocked 0.8 |
| deflect | 125 | Blocked | 2.3 | 12.0 | 58.1 | 0.0 | 0 | 180 | 600 | 320 | Blocked 0.8 |
| deflect | 100 | Deflected | 0.0 | 0.0 | 15.0 | 40.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 75 | Deflected | 0.0 | 0.0 | 15.0 | 40.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 50 | Deflected | 0.0 | 0.0 | 15.0 | 40.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 25 | Deflected | 0.0 | 0.0 | 15.0 | 40.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 0 | Deflected | 0.0 | 0.0 | 15.0 | 40.0 | 15 | 0 | 320 | 220 | Hit 8.0 |
| dash | 200 | Hit | 23.0 | 6.0 | 29.0 | 0.0 | 0 | 480 | 600 | 20 | Blocked 0.8 |
| dash | 150 | Hit | 23.0 | 6.0 | 29.0 | 0.0 | 0 | 480 | 600 | 20 | Blocked 0.8 |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | 600 | 468 | CounterHit 10.0 |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | 600 | 418 | CounterHit 10.0 |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | 600 | 368 | CounterHit 10.0 |
| roll | 300 | Hit | 23.0 | 6.0 | 29.0 | 0.0 | 0 | 480 | 600 | 20 | Blocked 0.8 |
| roll | 250 | Hit | 23.0 | 6.0 | 29.0 | 0.0 | 0 | 480 | 600 | 20 | Blocked 0.8 |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | 600 | 484 | CounterHit 10.0 |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | 600 | 434 | CounterHit 10.0 |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | 600 | 384 | CounterHit 10.0 |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | 600 | 334 | CounterHit 10.0 |
| roll | 0 | Hit | 23.0 | 6.0 | 29.0 | 0.0 | 0 | 480 | 600 | 20 | Blocked 0.8 |

## Guandao_Art (perilous weapon move)

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 32.0 | 0.0 | 31.2 | 0.0 | 0 | 480 | 583 | 3 | Blocked 0.8 |
| held guard |  | Hit | 32.0 | 12.0 | 100.0 | 0.0 | 0 | 2500 | 583 | -2017 | Blocked 0.8 |
| deflect | 150 | Hit | 32.0 | 12.0 | 100.0 | 0.0 | 0 | 2500 | 583 | -2017 | Blocked 0.8 |
| deflect | 125 | Hit | 32.0 | 12.0 | 100.0 | 0.0 | 0 | 2500 | 583 | -2017 | Blocked 0.8 |
| deflect | 100 | Deflected | 0.0 | 0.0 | 16.2 | 40.4 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 75 | Deflected | 0.0 | 0.0 | 16.2 | 40.4 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 50 | Deflected | 0.0 | 0.0 | 16.2 | 40.4 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 25 | Deflected | 0.0 | 0.0 | 16.2 | 40.4 | 15 | 0 | 320 | 220 | Hit 8.0 |
| deflect | 0 | Deflected | 0.0 | 0.0 | 16.2 | 40.4 | 15 | 0 | 320 | 220 | Hit 8.0 |
| dash | 200 | Hit | 32.0 | 6.0 | 31.2 | 0.0 | 0 | 480 | 583 | 3 | Blocked 0.8 |
| dash | 150 | Hit | 32.0 | 6.0 | 31.2 | 0.0 | 0 | 480 | 583 | 3 | Blocked 0.8 |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | 583 | 451 | Armored 8.0 |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | 583 | 401 | Armored 8.0 |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | 583 | 351 | CounterHit 10.0 |
| roll | 300 | Hit | 32.0 | 6.0 | 31.2 | 0.0 | 0 | 480 | 583 | 3 | Blocked 0.8 |
| roll | 250 | Hit | 32.0 | 6.0 | 31.2 | 0.0 | 0 | 480 | 583 | 3 | Blocked 0.8 |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | 583 | 467 | Armored 8.0 |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | 583 | 417 | Armored 8.0 |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | 583 | 367 | CounterHit 10.0 |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | 583 | 317 | CounterHit 10.0 |
| roll | 0 | Hit | 32.0 | 6.0 | 31.2 | 0.0 | 0 | 480 | 583 | 3 | Blocked 0.8 |

## boss PerilousThrust

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| held guard |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 150 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 125 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 100 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 75 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 50 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 25 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 0 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |

## boss PerilousCut

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| held guard |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 150 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 125 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 100 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 75 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 50 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 25 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 0 | Deflected | 0.0 | 0.0 | 10.5 | 75.0 | 15 | 0 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |

## boss PerilousGrab

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| held guard |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| deflect | 150 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| deflect | 125 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| deflect | 100 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| deflect | 75 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| deflect | 50 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| deflect | 25 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| deflect | 0 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 1200 | n/a | n/a | n/a |

## boss PerilousSweep

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| held guard |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 150 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 125 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 100 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 75 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 50 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 25 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 0 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |

## boss Barrage

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| held guard |  | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 150 | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 125 | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 100 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 75 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 50 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 25 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 0 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |

## boss ShieldCharge

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| held guard |  | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 150 | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 125 | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 100 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 75 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 50 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 25 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 0 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |

## area pulse, blockable

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| held guard |  | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 150 | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 125 | Blocked | 4.0 | 12.0 | 30.0 | 0.0 | 0 | 180 | n/a | n/a | n/a |
| deflect | 100 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 75 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 50 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 25 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| deflect | 0 | Deflected | 0.0 | 0.0 | 10.5 | 0.0 | 15 | 0 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |

## area pulse, unblockable

| Answer | Lead ms | Outcome | HP lost | Stamina spent | Own posture | Their posture | Qi gained | Defender free ms | Attacker free ms | Margin ms | Counter |
|---|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| nothing |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| held guard |  | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 150 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 125 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 100 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 75 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 50 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 25 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| deflect | 0 | Hit | 20.0 | 0.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 200 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 150 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| dash | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 32 | n/a | n/a | n/a |
| dash | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 82 | n/a | n/a | n/a |
| dash | 0 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 132 | n/a | n/a | n/a |
| roll | 300 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 250 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |
| roll | 200 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 16 | n/a | n/a | n/a |
| roll | 150 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 66 | n/a | n/a | n/a |
| roll | 100 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 116 | n/a | n/a | n/a |
| roll | 50 | Whiff | 0.0 | 0.0 | 0.0 | 0.0 | 5 | 166 | n/a | n/a | n/a |
| roll | 0 | Hit | 20.0 | 6.0 | 30.0 | 0.0 | 0 | 480 | n/a | n/a | n/a |

## Guard tapped on a rhythm (no read of the attack)

The key is pressed every period and held 50 ms. The contact lands once at each tick of the period. A press that meets
nothing spends no stamina, so the stamina column is the mean cost of the contact itself.

| Attack | Period ms | Deflected % | Blocked % | Hit % | Other % | Mean stamina |
|---|---:|---:|---:|---:|---:|---:|
| Jian light 1 (ordinary light) | 200 | 0 | 100 | 0 | 0 | 12.0 |
| Jian light 1 (ordinary light) | 250 | 0 | 93 | 7 | 0 | 11.2 |
| Jian light 1 (ordinary light) | 317 | 37 | 58 | 5 | 0 | 6.9 |
| Jian light 1 (ordinary light) | 400 | 29 | 46 | 25 | 0 | 5.5 |
| Jian light 1 (ordinary light) | 500 | 23 | 37 | 40 | 0 | 4.4 |
| Dao heavy (ordinary sweep) | 200 | 0 | 100 | 0 | 0 | 12.0 |
| Dao heavy (ordinary sweep) | 250 | 0 | 93 | 7 | 0 | 11.2 |
| Dao heavy (ordinary sweep) | 317 | 37 | 58 | 5 | 0 | 6.9 |
| Dao heavy (ordinary sweep) | 400 | 29 | 46 | 25 | 0 | 5.5 |
| Dao heavy (ordinary sweep) | 500 | 23 | 37 | 40 | 0 | 4.4 |
| boss PerilousThrust | 200 | 0 | 0 | 100 | 0 | 0.0 |
| boss PerilousThrust | 250 | 0 | 0 | 100 | 0 | 0.0 |
| boss PerilousThrust | 317 | 37 | 0 | 63 | 0 | 0.0 |
| boss PerilousThrust | 400 | 29 | 0 | 71 | 0 | 0.0 |
| boss PerilousThrust | 500 | 23 | 0 | 77 | 0 | 0.0 |
