# 이메일 인증 코드 API 요청사항

## 개요

이메일 회원가입 시 이메일 소유 확인을 위한 인증 코드 발송/검증 API.

Firebase 계정 생성 **이전** 단계에서 호출되므로, 인증 토큰 없이 (비로그인 상태) 접근 가능해야 함.

---

## API 엔드포인트

### 1. 인증 코드 발송

```
POST /api/v1/auth/email-verify/send
```

**Headers**
```
Content-Type: application/json
```

**Request Body**
```json
{
  "email": "user@example.com"
}
```

**동작**
1. 이메일 형식 유효성 검사
2. 6자리 숫자 코드 생성 (랜덤)
3. 코드를 서버에 저장 (TTL: 5분)
4. 해당 이메일로 인증 코드 발송
5. 동일 이메일로 재요청 시 기존 코드 무효화 후 새 코드 발급

**Response — 200 OK**
```json
{
  "message": "인증 코드가 발송되었습니다.",
  "expires_in": 300
}
```

**Error Responses**

| Status | 조건 | Body |
|--------|------|------|
| 400 | 이메일 형식 오류 | `{"detail": "유효하지 않은 이메일 형식입니다."}` |
| 429 | 발송 횟수 초과 (분당 3회 / 시간당 10회) | `{"detail": "요청이 너무 많습니다. 잠시 후 다시 시도하세요."}` |

---

### 2. 인증 코드 검증

```
POST /api/v1/auth/email-verify/confirm
```

**Headers**
```
Content-Type: application/json
```

**Request Body**
```json
{
  "email": "user@example.com",
  "code": "123456"
}
```

**동작**
1. 이메일 + 코드 조합이 저장된 값과 일치하는지 확인
2. TTL 만료 여부 확인
3. 검증 성공 시 해당 코드 삭제 (1회 사용)
4. 실패 횟수 5회 초과 시 해당 이메일 코드 무효화

**Response — 200 OK**
```json
{
  "verified": true
}
```

**Error Responses**

| Status | 조건 | Body |
|--------|------|------|
| 400 | 코드 불일치 | `{"detail": "인증 코드가 올바르지 않습니다."}` |
| 410 | 코드 만료 (TTL 초과) | `{"detail": "인증 코드가 만료되었습니다. 재발송해 주세요."}` |
| 422 | 시도 횟수 초과 (5회) | `{"detail": "시도 횟수를 초과했습니다. 코드를 재발송해 주세요."}` |
| 429 | Rate limit | `{"detail": "요청이 너무 많습니다."}` |

---

## 설계 요구사항

### 코드 규격
- 6자리 숫자 (000000 ~ 999999)
- 유효시간: 5분 (TTL)
- 1회 사용 후 삭제

### 저장소
- Redis 권장 (TTL 자동 만료)
- Key 형식: `email_verify:{email}` → Value: `{code}:{attempts}`

### Rate Limiting
- 발송: 동일 이메일 기준 분당 3회, 시간당 10회
- 검증: 동일 이메일 기준 코드당 5회 시도 제한

### 이메일 발송
- 제목: `[Liv_ay] 이메일 인증 코드`
- 본문 예시:
  ```
  인증 코드: 123456
  
  이 코드는 5분간 유효합니다.
  본인이 요청하지 않은 경우 이 이메일을 무시하세요.
  ```

### 보안
- 인증 토큰 불필요 (비로그인 API)
- IP 기반 추가 rate limiting 권장 (IP당 시간당 30회)
- 코드는 해시 저장 권장 (bcrypt/SHA-256)
- 이메일 존재 여부를 응답으로 노출하지 않음 (항상 200 반환)

---

## 프론트엔드 호출 흐름

```
[사용자]                  [프론트엔드]                [백엔드]              [Firebase]
   |                          |                         |                      |
   |-- 이메일+비밀번호 입력 -->|                         |                      |
   |                          |-- POST /send ---------->|                      |
   |                          |<-- 200 OK --------------|                      |
   |<-- "코드 입력" UI -------|                         |                      |
   |                          |                         |-- 이메일 발송 ------->|
   |-- 코드 입력 ------------>|                         |                      |
   |                          |-- POST /confirm ------->|                      |
   |                          |<-- 200 verified --------|                      |
   |                          |-- createUserWithEmail --|--------------------->|
   |                          |<-- UserCredential ------|<---------------------|
   |<-- 회원가입 완료 --------|                         |                      |
```

---

## 프론트엔드 구현 상태

- `ApiClient.sendEmailCode(email)` → `POST /auth/email-verify/send`
- `ApiClient.verifyEmailCode(email, code)` → `POST /auth/email-verify/confirm`
- 400/422 응답 시: "인증 코드가 올바르지 않습니다." 표시
- 코드 재발송 버튼 제공
