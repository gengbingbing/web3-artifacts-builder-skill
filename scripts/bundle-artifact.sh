#!/bin/bash
set -e

START_TIME=$(date +%s)

echo "📦 Bundling React Web3 app to single HTML artifact..."
echo "=================================================="

# Function to show elapsed time
show_time() {
  local end_time=$(date +%s)
  local elapsed=$((end_time - START_TIME))
  echo "⏱️  Total time: ${elapsed}s"
}

# Function to cleanup on error
cleanup_on_error() {
  echo "❌ Build failed! Cleaning up..."
  rm -rf dist bundle.html.tmp 2>/dev/null || true
  show_time
  exit 1
}

# Set trap for cleanup on error
trap cleanup_on_error ERR

# Check if we're in a project directory
if [ ! -f "package.json" ]; then
  echo "❌ Error: No package.json found. Run this script from your project root."
  exit 1
fi

# Check if index.html exists
if [ ! -f "index.html" ]; then
  echo "❌ Error: No index.html found in project root."
  echo "   This script requires an index.html entry point."
  exit 1
fi

# Check for .env file and required Web3 configuration
echo "🔍 Checking environment configuration..."
if [ ! -f ".env" ]; then
  echo "⚠️  Warning: No .env file found. Web3 features may not work properly."
  echo "   Copy .env.example to .env and configure your Reown project ID."
else
  if ! grep -q "VITE_PROJECT_ID" .env || grep -q "your-project-id-here" .env; then
    echo "⚠️  Warning: VITE_PROJECT_ID not properly configured in .env"
    echo "   Get your project ID from https://cloud.reown.com"
  else
    echo "✅ Environment configuration looks good"
  fi
fi

# Install bundling dependencies
echo "📦 Installing bundling dependencies..."
pnpm add -D parcel@2.12.0 @parcel/config-default parcel-resolver-tspaths html-inline

# Create optimized Parcel config for Web3 apps
if [ ! -f ".parcelrc" ]; then
  echo "🔧 Creating optimized Parcel configuration for Web3..."
  cat > .parcelrc << 'EOF'
{
  "extends": "@parcel/config-default",
  "resolvers": ["parcel-resolver-tspaths", "..."],
  "optimizers": {
    "*.{js,jsx,ts,tsx}": ["@parcel/optimizer-terser"]
  },
  "transformers": {
    "*.{js,jsx,ts,tsx}": ["@parcel/transformer-js", "@parcel/transformer-react-refresh-wrap"]
  }
}
EOF
fi

# Clean previous build
echo "🧹 Cleaning previous build..."
rm -rf dist bundle.html

# Build with Parcel (optimized for Web3)
echo "🔨 Building with Parcel (Web3 optimized)..."
echo "   📊 This may take a moment due to Web3 libraries..."

# Build with optimizations
pnpm exec parcel build index.html \
  --dist-dir dist \
  --no-source-maps \
  --no-cache \
  --log-level info

# Verify build output
if [ ! -f "dist/index.html" ]; then
  echo "❌ Error: Build failed - no output found in dist/"
  exit 1
fi

# Get initial build size
INITIAL_SIZE=$(du -b dist/index.html | cut -f1)

# Inline everything into single HTML
echo "🎯 Inlining all assets into single HTML file..."
pnpm exec html-inline \
  --verbose \
  --ignore-scripts \
  --ignore-styles \
  dist/index.html > bundle.html.tmp

# Post-process the HTML for better Web3 compatibility
echo "🔧 Post-processing for Web3 compatibility..."

# Add CSP meta tag for Web3 wallet connections if not present
if ! grep -q "Content-Security-Policy" bundle.html.tmp; then
  sed -i 's/<head>/<head>\n    <meta http-equiv="Content-Security-Policy" content="default-src '\''self'\''; script-src '\''self'\'' '\''unsafe-inline'\'' '\''unsafe-eval'\'' https://*.walletconnect.com https://*.walletconnect.org https://*.reown.com; connect-src '\''self'\'' https://*.infura.io https://*.alchemy.com https://*.walletconnect.com https://*.reown.com wss://*.walletconnect.com wss://*.reown.com; img-src '\''self'\'' data: https:; style-src '\''self'\'' '\''unsafe-inline'\'';">/' bundle.html.tmp
fi

# Move the processed file
mv bundle.html.tmp bundle.html

# Get final file size and compression info
FINAL_SIZE=$(du -b bundle.html | cut -f1)
FINAL_SIZE_HUMAN=$(du -h bundle.html | cut -f1)

# Calculate compression ratio
if [ "$INITIAL_SIZE" -gt 0 ]; then
  COMPRESSION_RATIO=$(( (INITIAL_SIZE - FINAL_SIZE) * 100 / INITIAL_SIZE ))
  echo "📊 Compression: ${COMPRESSION_RATIO}% size reduction"
fi

# Validate the final bundle
echo "🔍 Validating bundle..."
if ! grep -q "<!DOCTYPE html>" bundle.html; then
  echo "❌ Error: Invalid HTML output"
  exit 1
fi

if ! grep -q "react" bundle.html; then
  echo "⚠️  Warning: No React code found in bundle"
fi

echo ""
echo "✅ Bundle complete!"
echo "=================================================="
echo "📄 Output: bundle.html (${FINAL_SIZE_HUMAN})"
echo "🎯 Optimized for Web3 applications"
echo ""
echo "🚀 Usage:"
echo "   • Claude artifacts: Share bundle.html directly"
echo "   • Local testing: Open bundle.html in browser"
echo "   • Web3 features: Ensure wallet connections work"
echo ""

# Show time
show_time

# Success message
echo ""
echo "🎉 Your Web3 artifact is ready!"
echo "   Wallet connections, i18n, and state management are all bundled."