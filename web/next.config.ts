import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  reactStrictMode: true,
  async rewrites() {
    return [
      {
        source: "/paypal-checkout.html",
        destination: "/paypal-checkout",
      },
      {
        source: "/api/paypal/create-order.php",
        destination: "/api/paypal/create-order",
      },
      {
        source: "/api/paypal/capture-order.php",
        destination: "/api/paypal/capture-order",
      },
    ];
  },
};

export default nextConfig;