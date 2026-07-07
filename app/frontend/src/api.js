const BASE_URL = import.meta.env.VITE_API_BASE_URL || '/api';

async function handleResponse(res) {
  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    throw new Error(body.detail || `Request failed with status ${res.status}`);
  }
  return res.json();
}

export const api = {
  listRequests: () => fetch(`${BASE_URL}/requests`).then(handleResponse),

  getRequest: (id) => fetch(`${BASE_URL}/requests/${id}`).then(handleResponse),

  createRequest: (payload) =>
    fetch(`${BASE_URL}/requests`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload),
    }).then(handleResponse),

  approveRequest: (id) =>
    fetch(`${BASE_URL}/requests/${id}/approve`, { method: 'PUT' }).then(handleResponse),
};
