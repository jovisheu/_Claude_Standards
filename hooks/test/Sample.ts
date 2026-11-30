// 規範檢查的測試樣本：應標示 innerHTML 與 insertAdjacentHTML（不參與任何建置）
export function render(el: HTMLElement, text: string) {
  el.innerHTML = text
  el.insertAdjacentHTML('beforeend', text)
  if (el.innerHTML === '') el.textContent = text
}
