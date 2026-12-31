package main

import (
	"bufio"
	"context"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"sync"
	"time"

	quicky "github.com/hui1601/Quicky/lib"
)

type inMsg struct {
	Cmd string `json:"cmd"`
	Hex string `json:"hex,omitempty"`
}

var outMu sync.Mutex

func emit(v any) {
	b, err := json.Marshal(v)
	if err != nil {
		return
	}
	outMu.Lock()
	_, _ = fmt.Fprintf(os.Stdout, "%s\n", b)
	outMu.Unlock()
}

func emitStatus(connected bool, mac, vendor, model string) {
	emit(map[string]any{
		"type":      "status",
		"connected": connected,
		"mac":       mac,
		"vendor":    vendor,
		"model":     model,
	})
}

func emitErr(msg string) {
	emit(map[string]any{
		"type":    "error",
		"message": msg,
	})
}

func decodeANC(raw []byte) (mode, scene string, level int) {
	if len(raw) < 3 {
		return "", "", 0
	}
	switch raw[0] {
	case 0x02:
		return "off", "", 0
	case 0x03:
		return "transparency", "", 0
	case 0x01:
		switch raw[1] {
		case 0x01:
			return "anc", "noisy", int(raw[2]) + 1
		case 0x02:
			return "anc", "commuting", int(raw[2]) + 1
		case 0x03:
			return "anc", "indoor", int(raw[2]) + 1
		case 0x04:
			return "anc", "wind", 0
		case 0x05:
			return "anc", "adaptive", 0
		default:
			return "anc", "adaptive", 0
		}
	default:
		return "", "", 0
	}
}

type daemon struct {
	mu      sync.Mutex
	client  *quicky.Client
	mac     string
	vendor  string
	model   string
	closing bool
	discCh  chan struct{}
	retryCh chan struct{}
}

func newDaemon() *daemon {
	return &daemon{
		discCh:  make(chan struct{}, 1),
		retryCh: make(chan struct{}, 1),
	}
}

func (d *daemon) scanOne(ctx context.Context, timeout time.Duration) (quicky.ScanResult, bool) {
	_ = quicky.MustEnable()
	scanner := quicky.NewScanner()
	foundCh := make(chan quicky.ScanResult, 1)
	doneCh := make(chan struct{})

	go func() {
		defer close(doneCh)
		_ = scanner.Scan(func(res quicky.ScanResult) {
			select {
			case foundCh <- res:
				_ = scanner.StopScan()
			default:
			}
		})
	}()

	timer := time.NewTimer(timeout)
	defer timer.Stop()

	select {
	case res := <-foundCh:
		_ = scanner.StopScan()
		<-doneCh
		return res, true
	case <-timer.C:
		_ = scanner.StopScan()
		<-doneCh
		return quicky.ScanResult{}, false
	case <-ctx.Done():
		_ = scanner.StopScan()
		<-doneCh
		return quicky.ScanResult{}, false
	}
}

func sleepCtx(ctx context.Context, d time.Duration) bool {
	timer := time.NewTimer(d)
	defer timer.Stop()
	select {
	case <-timer.C:
		return true
	case <-ctx.Done():
		return false
	}
}

func (d *daemon) connect(ctx context.Context) error {
	res, ok := d.scanOne(ctx, 10*time.Second)
	if !ok {
		return fmt.Errorf("earbuds not found nearby (check they are out of case, or close QCY app on phone)")
	}

	mac := res.BLEAddress
	if mac == "" {
		mac = res.Address.String()
	}
	model := res.Name
	if p, ok := res.GetProductInfo(); ok && p.Title != "" {
		model = p.Title
	}
	vendor := res.Vendor.String()

	if res.Advertisement != nil {
		emit(map[string]any{
			"type":  "battery",
			"left":  int(res.Advertisement.LeftBattery),
			"right": int(res.Advertisement.RightBattery),
			"case":  int(res.Advertisement.BoxBattery),
		})
	}

	client, err := quicky.NewFromScan(res)
	if err != nil {
		return err
	}

	cctx, cancel := context.WithTimeout(ctx, 20*time.Second)
	defer cancel()
	if err := client.Connect(cctx); err != nil {
		_ = client.Disconnect()
		return err
	}

	// Start reading Events() only after Connect succeeds so failed attempts never leak a goroutine.
	go func() {
		for ev := range client.Events() {
			d.handleEvent(ev)
		}
	}()

	d.mu.Lock()
	d.client = client
	d.mac = mac
	d.vendor = vendor
	d.model = model
	d.mu.Unlock()

	emitStatus(true, mac, vendor, model)

	// Wait briefly for the initial RCSP handshake, then query live ANC/settings state.
	go func() {
		if !sleepCtx(ctx, 1400*time.Millisecond) {
			return
		}
		d.queryState(ctx)
	}()
	return nil
}

func (d *daemon) handleEvent(ev quicky.Event) {
	switch ev.Type {
	case quicky.EventDisconnected:
		d.mu.Lock()
		mac, vendor, model := d.mac, d.vendor, d.model
		d.client = nil
		d.mu.Unlock()
		emitStatus(false, mac, vendor, model)
		select {
		case d.discCh <- struct{}{}:
		default:
		}
		return
	case quicky.EventConnected:
		return
	}

	switch ev.CmdID {
	case 0x17:
		if len(ev.Raw) >= 3 {
			mode, scene, level := decodeANC(ev.Raw)
			if mode != "" {
				emit(map[string]any{
					"type":  "anc",
					"mode":  mode,
					"scene": scene,
					"level": level,
					"raw":   strings.ToUpper(hex.EncodeToString(ev.Raw)),
				})
			}
		}
	case 0x10:
		if len(ev.Raw) >= 1 {
			emit(map[string]any{
				"type":    "sleep",
				"enabled": ev.Raw[0] == 0x01,
			})
		}
	case 0x09:
		if len(ev.Raw) >= 1 {
			emit(map[string]any{
				"type":    "gaming",
				"enabled": ev.Raw[0] == 0x01,
			})
		}
	case 0x2F:
		if len(ev.Raw) >= 3 {
			emit(map[string]any{
				"type":  "battery",
				"left":  int(ev.Raw[0]),
				"right": int(ev.Raw[1]),
				"case":  int(ev.Raw[2]),
			})
		}
	}
}

func (d *daemon) queryState(ctx context.Context) {
	d.mu.Lock()
	c := d.client
	d.mu.Unlock()
	if c == nil || !c.Connected() {
		return
	}
	for _, id := range []byte{0x17, 0x10, 0x09, 0x2F} {
		if err := c.RequestData(id); err != nil {
			emitErr(fmt.Sprintf("query 0x%02X failed: %v", id, err))
		}
		if !sleepCtx(ctx, 80*time.Millisecond) {
			return
		}
	}
}

func (d *daemon) sendRaw(hexStr string) error {
	cleaned := strings.ReplaceAll(strings.TrimSpace(hexStr), " ", "")
	data, err := hex.DecodeString(cleaned)
	if err != nil || len(data) < 1 {
		return fmt.Errorf("invalid hex command: %q", hexStr)
	}
	d.mu.Lock()
	c := d.client
	d.mu.Unlock()
	if c == nil || !c.Connected() {
		return fmt.Errorf("not connected")
	}
	if err := c.SendRawCommand(data[0], data[1:]); err != nil {
		return err
	}
	return nil
}

func (d *daemon) shutdown() {
	d.mu.Lock()
	d.closing = true
	c := d.client
	d.client = nil
	d.mu.Unlock()
	if c != nil {
		_ = c.Disconnect()
	}
}

func (d *daemon) isClosing() bool {
	d.mu.Lock()
	defer d.mu.Unlock()
	return d.closing
}

func main() {
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	d := newDaemon()

	// Connection supervisor loop: connects once and retries with exponential backoff
	// so idle scanning does not drain battery when earbuds are away or in their case.
	go func() {
		emitStatus(false, "", "", "")
		backoff := 2 * time.Second
		const maxBackoff = 60 * time.Second
		for !d.isClosing() {
			if err := d.connect(ctx); err != nil {
				if d.isClosing() || ctx.Err() != nil {
					return
				}
				emitErr(err.Error())
				select {
				case <-time.After(backoff):
					backoff *= 2
					if backoff > maxBackoff {
						backoff = maxBackoff
					}
				case <-d.retryCh:
					backoff = 2 * time.Second
				case <-ctx.Done():
					return
				}
				continue
			}
			backoff = 2 * time.Second
			select {
			case <-d.discCh:
				if !sleepCtx(ctx, 1500*time.Millisecond) {
					return
				}
			case <-ctx.Done():
				return
			}
		}
	}()

	// Stdin command loop.
	scanner := bufio.NewScanner(os.Stdin)
	for scanner.Scan() {
		line := strings.TrimSpace(scanner.Text())
		if line == "" {
			continue
		}
		var msg inMsg
		if err := json.Unmarshal([]byte(line), &msg); err != nil {
			emitErr("invalid json: " + err.Error())
			continue
		}
		switch msg.Cmd {
		case "refresh":
			go d.queryState(ctx)
		case "retry":
			select {
			case d.retryCh <- struct{}{}:
			default:
			}
		case "raw":
			if err := d.sendRaw(msg.Hex); err != nil {
				emitErr(err.Error())
			}
		case "quit":
			cancel()
			d.shutdown()
			return
		default:
			emitErr("unknown cmd: " + msg.Cmd)
		}
	}

	cancel()
	d.shutdown()
}
