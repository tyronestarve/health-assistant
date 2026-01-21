import { auth } from "@/auth"
import { NextResponse } from "next/server"

export default auth((req) => {
  const isAuth = !!req.auth
  const isAuthPage = req.nextUrl.pathname.startsWith('/api/auth')

  if (!isAuth && !isAuthPage) {
    return NextResponse.redirect(new URL("/api/auth/signin", req.url))
  }
})

// Optionally, don't invoke Middleware on some paths
export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico).*)"],
}
