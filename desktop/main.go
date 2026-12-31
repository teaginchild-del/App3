//go:build windows

// Foliage.exe: shows Foliage.html in its own window, using the WebView2 engine that
// comes with Windows. It only shows the page: it installs nothing, starts no other
// programs itself, and answers every web request from the page with a refusal.
package main

import (
	_ "embed"
	"fmt"
	"log"
	"math"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
	"unsafe"

	"github.com/wailsapp/go-webview2/pkg/edge"
	"github.com/wailsapp/go-webview2/webviewloader"
	"golang.org/x/sys/windows"
)

//go:embed Foliage.html
var page []byte

// The page's address inside the window. It is answered from memory below, never from a network.
const home = "https://foliage.localhost/"

const (
	wmDestroy       = 0x0002
	wmMove          = 0x0003
	wmSize          = 0x0005
	wmSetFocus      = 0x0007
	wmGetMinMaxInfo = 0x0024
	wmDpiChanged    = 0x02E0

	overlappedWindow = 0x00CF0000
	swShow           = 5
	swpNoZOrder      = 0x0004
	swpNoActivate    = 0x0010
)

var (
	user32   = windows.NewLazySystemDLL("user32.dll")
	kernel32 = windows.NewLazySystemDLL("kernel32.dll")
	browser  *edge.Chromium
)

type (
	point struct{ x, y int32 }
	rect  struct{ left, top, right, bottom int32 }
	msg   struct {
		hwnd    uintptr
		message uint32
		wParam  uintptr
		lParam  uintptr
		time    uint32
		pt      point
	}
	wndClassEx struct {
		size, style                        uint32
		wndProc                            uintptr
		clsExtra, wndExtra                 int32
		instance, icon, cursor, background uintptr
		menuName, className                *uint16
		iconSm                             uintptr
	}
	minMaxInfo struct{ reserved, maxSize, maxPosition, minTrack, maxTrack point }
)

func main() {
	runtime.LockOSThread()
	// Load Windows' own libraries only from its system folder, never from beside this program.
	if off("dll") {
	} else if err := windows.SetDefaultDllDirectories(windows.LOAD_LIBRARY_SEARCH_SYSTEM32); err != nil {
		fatal(err)
	}
	if v, err := webviewloader.GetAvailableCoreWebView2BrowserVersionString(""); err != nil || v == "" {
		fatal(fmt.Errorf("it needs Microsoft Edge WebView2, which is missing from this computer. Ask IT to install it"))
	}
	data, err := os.UserCacheDir() // %LOCALAPPDATA%
	if err != nil {
		fatal(err)
	}

	go func() {
		time.Sleep(6 * time.Second)
		b := make([]byte, 1<<16)
		log.Printf("messages %v\n%s", counts, b[:runtime.Stack(b, true)])
	}()
	hwnd := newWindow()
	if off("before") {
		call("ShowWindow", hwnd, swShow)
	}
	switch os.Getenv("OFF") {
	case "plain":
		page = []byte("<!doctype html><title>x</title><h1>Choose files plain</h1>")
	case "nocsp":
		i := strings.Index(string(page), "<meta http-equiv")
		j := strings.Index(string(page), "<title>")
		page = append(append([]byte{}, page[:i]...), page[j:]...)
	}
	b := edge.NewChromium()
	b.ProcessFailedCallback = func(_ *edge.ICoreWebView2, a *edge.ICoreWebView2ProcessFailedEventArgs) {
		k, e := a.GetProcessFailedKind()
		log.Print("PROCESS FAILED ", k, e)
	}
	browser = b
	browser.SetErrorCallback(fatal)
	browser.DataPath = filepath.Join(data, "Foliage", "Window")
	browser.SetGlobalPermission(edge.CoreWebView2PermissionStateDeny) // camera, location and so on
	browser.WebResourceRequestedCallback = respond
	browser.Embed(hwnd)
	settings, err := browser.GetSettings()
	if err != nil {
		fatal(err)
	}
	for _, turnOff := range []func(bool) error{
		settings.PutAreDevToolsEnabled, settings.PutAreHostObjectsAllowed, settings.PutIsWebMessageEnabled, settings.PutIsStatusBarEnabled,
	} {
		if off("settings") {
			break
		}
		if err := turnOff(false); err != nil {
			fatal(err)
		}
	}
	browser.AddWebResourceRequestedFilter("*", edge.COREWEBVIEW2_WEB_RESOURCE_CONTEXT_ALL)
	if off("early") {
		call("ShowWindow", hwnd, swShow)
	}
	fit(hwnd)
	browser.NavigationCompletedCallback = func(*edge.ICoreWebView2, *edge.ICoreWebView2NavigationCompletedEventArgs) {
		log.Print("navigation completed")
		b, e := browser.GetController().GetBounds()
		log.Print("bounds ", b, e)
		if c := browser.GetController().GetICoreWebView2Controller3(); c != nil {
			x, e := c.GetRasterizationScale()
			log.Print("scale ", x, e)
		}
	}
	if off("response") {
		browser.NavigateToString(string(page))
	} else {
		browser.Navigate(home)
	}
	call("ShowWindow", hwnd, swShow)
	if !off("focus") {
		browser.Focus()
	}

	var m msg
	for int32(call("GetMessageW", uintptr(unsafe.Pointer(&m)), 0, 0, 0)) > 0 {
		call("TranslateMessage", uintptr(unsafe.Pointer(&m)))
		call("DispatchMessageW", uintptr(unsafe.Pointer(&m)))
	}
}

// respond gives the page for its own address and refuses everything else.
func respond(request *edge.ICoreWebView2WebResourceRequest, args *edge.ICoreWebView2WebResourceRequestedEventArgs) {
	address, err := request.GetUri()
	if err == nil && (strings.HasPrefix(address, "blob:") || strings.HasPrefix(address, "data:")) {
		return // made by the page itself, such as the finished PDF
	}
	status, reason, headers := 403, "Forbidden", ""
	if err == nil && address == home {
		status, reason = 200, "OK"
		headers = "Content-Type: text/html; charset=utf-8\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\nCache-Control: no-store"
	}
	response, err := browser.Environment().CreateWebResourceResponse(nil, status, reason, headers)
	if err != nil {
		fatal(err)
	}
	defer response.Release()
	log.Printf("%d %.80s", status, address)
	if status == 200 {
		if err := response.PutByteContent(page); err != nil {
			fatal(err)
		}
	}
	if err := args.PutResponse(response); err != nil {
		fatal(err)
	}
}

func newWindow() uintptr {
	instance, _, _ := kernel32.NewProc("GetModuleHandleW").Call(0)
	icon := call("LoadIconW", instance, 1)
	class := wndClassEx{wndProc: windows.NewCallback(onMessage), instance: instance, icon: icon, iconSm: icon,
		cursor: call("LoadCursorW", 0, 32512), className: utf16("Foliage")}
	class.size = uint32(unsafe.Sizeof(class))
	call("RegisterClassExW", uintptr(unsafe.Pointer(&class)))

	// 900x900 at the display's scaling, or less on a small screen, in the middle.
	dpi, screenW, screenH := call("GetDpiForSystem"), call("GetSystemMetrics", 0), call("GetSystemMetrics", 1)
	w, h := min(900*dpi/96, screenW*94/100), min(900*dpi/96, screenH*86/100)
	hwnd := call("CreateWindowExW", 0, uintptr(unsafe.Pointer(class.className)), uintptr(unsafe.Pointer(utf16("Foliage"))),
		overlappedWindow, (screenW-w)/2, (screenH-h)/2, w, h, 0, 0, instance, 0)
	if hwnd == 0 {
		fatal(fmt.Errorf("Windows couldn't open a window"))
	}
	return hwnd
}

func onMessage(hwnd, message, wParam, lParam uintptr) uintptr {
	counts[message]++
	ready := browser != nil && browser.GetController() != nil
	switch message {
	case wmSize:
		if ready {
			browser.Resize()
		}
	case wmMove:
		if ready && !off("move") {
			browser.NotifyParentWindowPositionChanged()
		}
	case wmSetFocus:
		if ready && !off("focus") {
			browser.Focus()
		}
	case wmGetMinMaxInfo:
		dpi := int32(call("GetDpiForWindow", hwnd))
		if dpi == 0 {
			dpi = 96
		}
		(*minMaxInfo)(pointer(lParam)).minTrack = point{420 * dpi / 96, 480 * dpi / 96}
		return 0
	case wmDpiChanged: // moved to a screen with different scaling
		r := (*rect)(pointer(lParam))
		call("SetWindowPos", hwnd, 0, uintptr(r.left), uintptr(r.top), uintptr(r.right-r.left), uintptr(r.bottom-r.top), swpNoZOrder|swpNoActivate)
		if ready {
			fit(hwnd)
		}
		return 0
	case wmDestroy:
		call("PostQuitMessage", 0)
		return 0
	}
	return call("DefWindowProcW", hwnd, message, wParam, lParam)
}

// fit matches the page to the window's size and the screen's scaling.
func fit(hwnd uintptr) {
	if c := browser.GetController().GetICoreWebView2Controller3(); c != nil && !off("scale") {
		// Called directly because the library's own method passes the number wrongly.
		scale := float64(call("GetDpiForWindow", hwnd)) / 96
		c.Vtbl.PutRasterizationScale.Call(uintptr(unsafe.Pointer(c)), uintptr(math.Float64bits(scale)))
	}
	browser.Resize()
	if off("show") {
		log.Print("show ", browser.Show())
	}
}

// The next line keeps anything Windows is given a pointer to from moving during the call.
//
//go:uintptrescapes
func call(name string, args ...uintptr) uintptr {
	r, _, _ := user32.NewProc(name).Call(args...)
	return r
}

func utf16(s string) *uint16 {
	p, _ := windows.UTF16PtrFromString(s)
	return p
}

func fatal(err error) {
	windows.MessageBox(0, utf16("Foliage can't start: "+err.Error()), utf16("Foliage"), windows.MB_ICONERROR)
	os.Exit(1)
}

func off(what string) bool { return os.Getenv("OFF") == what }

var counts = map[uintptr]int{}

// pointer turns an address Windows passed in a message into a Go pointer.
func pointer(address uintptr) unsafe.Pointer { return *(*unsafe.Pointer)(unsafe.Pointer(&address)) }
