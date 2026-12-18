package jepa

import (
	"testing"
	"time"
)

func setEnv(t *testing.T, kv map[string]string) {
	t.Helper()
	for _, name := range []string{
		"RURU_JEPA_MODE", "RURU_JEPA_URL", "RURU_JEPA_TOKEN", "RURU_JEPA_RECORD",
		"RURU_JEPA_TIMEOUT", "RURU_JEPA_TAU_SURPRISE", "RURU_JEPA_TAU_UNCERTAIN",
	} {
		t.Setenv(name, kv[name])
	}
}

func TestFromEnvDefaultsToOff(t *testing.T) {
	setEnv(t, nil)
	c, err := FromEnv()
	want := Config{Mode: ModeOff, Timeout: 25 * time.Millisecond, TauSurprise: 1, TauUncertain: 0.5}
	if err != nil || c != want || c.Enabled() {
		t.Fatalf("FromEnv() = %+v, %v", c, err)
	}
}

func TestFromEnvReadsEveryVariable(t *testing.T) {
	setEnv(t, map[string]string{
		"RURU_JEPA_MODE": " Active ", "RURU_JEPA_URL": "http://jepa:8790", "RURU_JEPA_TOKEN": testToken,
		"RURU_JEPA_RECORD": "true", "RURU_JEPA_TIMEOUT": "40ms",
		"RURU_JEPA_TAU_SURPRISE": "1.5", "RURU_JEPA_TAU_UNCERTAIN": "0.25",
	})
	c, err := FromEnv()
	want := Config{
		Mode: ModeActive, URL: "http://jepa:8790", Token: testToken, Record: true,
		Timeout: 40 * time.Millisecond, TauSurprise: 1.5, TauUncertain: 0.25,
	}
	if err != nil || c != want || !c.Enabled() {
		t.Fatalf("FromEnv() = %+v, %v", c, err)
	}
	// Recording alone is enough to start the engine, without any service.
	setEnv(t, map[string]string{"RURU_JEPA_RECORD": "1"})
	if c, err := FromEnv(); err != nil || c.Mode != ModeOff || !c.Record || !c.Enabled() {
		t.Fatalf("recording alone: %+v, %v", c, err)
	}
}

func TestFromEnvRefusesWhatItCannotRead(t *testing.T) {
	for name, env := range map[string]map[string]string{
		"unknown mode":           {"RURU_JEPA_MODE": "on"},
		"shadow without address": {"RURU_JEPA_MODE": "shadow", "RURU_JEPA_TOKEN": testToken},
		"active without token":   {"RURU_JEPA_MODE": "active", "RURU_JEPA_URL": "http://jepa:8790"},
		"address with a path":    {"RURU_JEPA_MODE": "shadow", "RURU_JEPA_URL": "http://jepa:8790/v1", "RURU_JEPA_TOKEN": testToken},
		"command as the token":   {"RURU_JEPA_MODE": "shadow", "RURU_JEPA_URL": "http://jepa:8790", "RURU_JEPA_TOKEN": "$(openssl rand -hex 32)"},
		"variable as the token":  {"RURU_JEPA_TOKEN": "${RURU_JEPA_TOKEN_FROM_A_VAULT}"},
		"record":                 {"RURU_JEPA_RECORD": "sometimes"},
		"timeout":                {"RURU_JEPA_TIMEOUT": "fast"},
		"timeout too long":       {"RURU_JEPA_TIMEOUT": "5s"},
		"timeout too short":      {"RURU_JEPA_TIMEOUT": "10us"},
		"threshold":              {"RURU_JEPA_TAU_SURPRISE": "high"},
		"negative threshold":     {"RURU_JEPA_TAU_UNCERTAIN": "-1"},
		"zero threshold":         {"RURU_JEPA_TAU_SURPRISE": "0"},
	} {
		setEnv(t, env)
		if c, err := FromEnv(); err == nil {
			t.Errorf("%s: accepted as %+v", name, c)
		}
	}
}
