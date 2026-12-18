package enrich

import (
	"os"
	"testing"

	"github.com/zebracherry/ruru/db"
)

func TestMain(m *testing.M) {
	db.SuffixTestDatabase("enrich")
	os.Exit(m.Run())
}
