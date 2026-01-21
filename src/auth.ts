import NextAuth from "next-auth"
import Google from "next-auth/providers/google"

export const { handlers, auth, signIn, signOut } = NextAuth({
  providers: [Google],
  callbacks: {
    async signIn({ profile }) {
      if (!profile?.email) return false

      // Allow only specific user
      // You can add more emails to this list or use a domain check like:
      // return profile.email.endsWith("@google.com")
      const allowedEmails = ["starvetyrone@gmail.com"];
      const allowedDomains = ["google.com", "zhangheng.altostrat.com"];

      const emailDomain = profile.email.split("@")[1];

      return allowedEmails.includes(profile.email) || allowedDomains.includes(emailDomain);
    },
    authorized: async ({ auth }) => {
      // Logged in users are authenticated, otherwise redirect to login
      return !!auth
    },
  },
})
