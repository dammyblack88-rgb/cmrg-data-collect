import {defineConfig} from 'vite';
import react from '@vitejs/plugin-react';

const apiProxyTarget=process.env.CMRG_DEV_API_PROXY_TARGET||'http://127.0.0.1:8000';

export default defineConfig({
 plugins:[react()],
 server:{
  port:5173,
  proxy:{'/api':{target:apiProxyTarget,changeOrigin:true,ws:true}},
 },
 build:{
  outDir:'dist',
  rollupOptions:{
   output:{
    manualChunks(id){
     if (!id.includes("node_modules")) return undefined;
     if (id.includes("/recharts/")) return "charts-recharts";
     if (
      id.includes("/d3-") ||
      id.includes("/victory-vendor/")
     ) return "charts-d3";
     if (id.includes("/leaflet/") || id.includes("/react-leaflet/")) return "maps";
     if (id.includes("/jspdf-autotable/")) return "pdf-table";
     if (id.includes("/jspdf/")) return "pdf-core";
     if (id.includes("/html2canvas/")) return "pdf-capture";
     if (id.includes("/dompurify/")) return "pdf-sanitize";
     if (
      id.includes("/react/") ||
      id.includes("/react-dom/") ||
      id.includes("/scheduler/")
     ) return "vendor-react";
    },
   },
  },
 },
});