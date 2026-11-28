import React from 'react';
import ReactDOM from 'react-dom/client';
import { BrowserRouter, HashRouter } from 'react-router-dom';
import { isBase44 } from './api/base44Client';
import App from './App';
import './index.css';

// Hash URLs (#/records) work when the page is opened as a local file or embedded;
// Base44 hosting serves real paths, which the QuickBooks OAuth callback needs.
const Router = isBase44 ? BrowserRouter : HashRouter;

ReactDOM.createRoot(document.getElementById('root')).render(
  <React.StrictMode>
    <Router>
      <App />
    </Router>
  </React.StrictMode>,
);
