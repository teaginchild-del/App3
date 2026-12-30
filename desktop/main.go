//go:build windows

// Foliage.exe: shows Foliage.html in its own window, using the WebView2 engine
// that comes with Windows. There is no server and nothing goes online.
package main

import (
	"bytes"
	_ "embed"
	"net/url"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"sync"
	"syscall"
	"time"

	webview2 "github.com/jchv/go-webview2"
	"golang.org/x/sys/windows"
)

//go:embed Foliage.html
var page []byte

var user32 = windows.NewLazySystemDLL("user32.dll")

func main() {
	home := filepath.Join(os.Getenv("LOCALAPPDATA"), "Foliage")
	file := filepath.Join(home, "Foliage.html")
	if err := os.MkdirAll(home, 0o755); err != nil {
		fatal(err)
	}
	if old, _ := os.ReadFile(file); !bytes.Equal(old, page) {
		if err := os.WriteFile(file, page, 0o644); err != nil {
			fatal(err)
		}
	}

	var setup sync.WaitGroup
	setup.Add(1)
	go func() { defer setup.Done(); install(home) }()
	show(home, (&url.URL{Scheme: "file", Path: "/" + filepath.ToSlash(file)}).String())
	setup.Wait() // don't quit halfway through adding the icon
}

func show(home, address string) {
	runtime.LockOSThread()
	width, height := windowSize()
	w := webview2.NewWithOptions(webview2.WebViewOptions{
		DataPath: filepath.Join(home, "Window"), AutoFocus: true,
		WindowOptions: webview2.WindowOptions{Title: "Foliage", Width: width, Height: height, IconId: 1, Center: true},
	})
	if w == nil { // no WebView2 on this computer: use an Edge window, or any browser
		for _, base := range []string{os.Getenv("ProgramFiles(x86)"), os.Getenv("ProgramFiles")} {
			if exec.Command(filepath.Join(base, `Microsoft\Edge\Application\msedge.exe`), "--app="+address).Start() == nil {
				return
			}
		}
		if err := exec.Command("rundll32", "url.dll,FileProtocolHandler", address).Start(); err != nil {
			fatal(err)
		}
		return
	}
	defer w.Destroy()
	w.SetSize(420, 480, webview2.HintMin)
	w.Navigate(address)
	w.Run()
}

// windowSize is 900x900 at the display's scaling, or less on a small screen.
func windowSize() (w, h uint) {
	dpi, _, _ := user32.NewProc("GetDpiForSystem").Call()
	screenW, _, _ := user32.NewProc("GetSystemMetrics").Call(0)
	screenH, _, _ := user32.NewProc("GetSystemMetrics").Call(1)
	if dpi == 0 || screenW == 0 || screenH == 0 {
		return 900, 700
	}
	return uint(min(900*dpi/96, screenW*94/100)), uint(min(900*dpi/96, screenH*86/100))
}

// install copies the program to a permanent home and adds desktop and Start menu
// icons, once. Opening a newer Foliage.exe later updates the installed copy.
func install(home string) {
	exe, err := os.Executable()
	if err != nil || os.Getenv("FOLIAGE_NO_INSTALL") != "" {
		return
	}
	target := filepath.Join(os.Getenv("LOCALAPPDATA"), "Programs", "Foliage", "Foliage.exe")
	if !strings.EqualFold(target, exe) {
		err := copyProgram(exe, target)
		for try := 0; err != nil && try < 20; try++ { // a virus scan can hold the file for a moment
			time.Sleep(500 * time.Millisecond)
			err = copyProgram(exe, target)
		}
		if err != nil {
			os.WriteFile(filepath.Join(home, "setup-problem.txt"), []byte(err.Error()), 0o644)
			if _, err := os.Stat(target); err != nil {
				return // nothing installed, so there is nothing for an icon to open
			}
		}
	}
	done := filepath.Join(home, "icon-added")
	if _, err := os.Stat(done); err == nil {
		return // don't bring back an icon the user deleted
	}
	const script = `$ErrorActionPreference='Stop'
$sh = New-Object -ComObject WScript.Shell
foreach ($place in 'Desktop','Programs') {
  $s = $sh.CreateShortcut((Join-Path $sh.SpecialFolders.Item($place) 'Foliage.lnk'))
  $s.TargetPath = $env:FOLIAGE_TARGET
  $s.Arguments = ''
  $s.WorkingDirectory = Split-Path -Parent $env:FOLIAGE_TARGET
  $s.IconLocation = $env:FOLIAGE_TARGET + ',0'
  $s.Description = 'Combine PDFs and images'
  $s.Save()
}`
	cmd := exec.Command("powershell", "-NoProfile", "-NonInteractive", "-Command", script)
	cmd.Env = append(os.Environ(), "FOLIAGE_TARGET="+target)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	if cmd.Run() == nil {
		os.WriteFile(done, nil, 0o644)
	}
}

func copyProgram(from, to string) error {
	mine, err := os.ReadFile(from)
	if err != nil {
		return err
	}
	if theirs, _ := os.ReadFile(to); bytes.Equal(mine, theirs) {
		return nil
	}
	if err = os.MkdirAll(filepath.Dir(to), 0o755); err != nil {
		return err
	}
	if err = os.WriteFile(to+".new", mine, 0o755); err != nil {
		return err
	}
	// Windows won't overwrite a program that is open, but it can be renamed.
	os.Remove(to + ".old")
	moved := os.Rename(to, to+".old") == nil
	if err = os.Rename(to+".new", to); err != nil {
		if moved {
			os.Rename(to+".old", to)
		}
		return err
	}
	os.Remove(to + ".old")
	windows.NewLazySystemDLL("shell32.dll").NewProc("SHChangeNotify").Call(0x08000000, 0, 0, 0) // redraw icons
	return nil
}

func fatal(err error) {
	text, _ := windows.UTF16PtrFromString("Foliage can't start: " + err.Error())
	title, _ := windows.UTF16PtrFromString("Foliage")
	windows.MessageBox(0, text, title, windows.MB_ICONERROR)
	os.Exit(1)
}
