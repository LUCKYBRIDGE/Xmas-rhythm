// Shared footer for the web app and the world map: inquiry form, privacy, sources and copyright.
// Usage: <footer class="site-footer" data-site-footer data-info="info.html"></footer>
(() => {
  const EMAIL = "lucky20220528@gmail.com";
  const TOPICS = {
    data: {
      label: "기재 오류 문의 (지명·경계·통계)",
      body: "■ 지역 이름:\n■ 잘못된 내용:\n■ 바른 내용과 근거 자료(링크):\n",
    },
    bug: {
      label: "게임 오류 신고",
      body: "■ 게임(선물 배달·선물펀치·세계지도):\n■ 기기와 브라우저:\n■ 일어난 일:\n",
    },
    other: { label: "기타 문의", body: "" },
  };

  function element(tag, props = {}, children = []) {
    const node = Object.assign(document.createElement(tag), props);
    node.append(...children);
    return node;
  }

  function mailto(topic, message) {
    const subject = "[리듬 산타] " + TOPICS[topic].label;
    return "mailto:" + EMAIL + "?subject=" + encodeURIComponent(subject)
      + "&body=" + encodeURIComponent(message || TOPICS[topic].body);
  }

  function contactDialog() {
    const select = element("select", { id: "contact-topic" },
      Object.entries(TOPICS).map(([value, { label }]) => element("option", { value, textContent: label })));
    const message = element("textarea", { id: "contact-message", rows: 6, value: TOPICS.data.body });
    const send = element("a", { className: "site-footer__primary", textContent: "메일 앱으로 보내기" });
    const copy = element("button", { type: "button", className: "site-footer__button", textContent: "주소 복사" });
    const status = element("p", { className: "site-footer__status", role: "status" });
    const close = element("button", { type: "button", className: "site-footer__button", textContent: "닫기" });
    const dialog = element("dialog", { className: "site-footer__dialog" }, [
      element("h2", { id: "contact-title", textContent: "문의하기" }),
      element("p", { textContent: "지명·경계·인구 같은 기재 오류나 게임 오류를 알려 주세요. 보내기를 누르면 메일 앱이 열려요." }),
      element("label", { htmlFor: "contact-topic", textContent: "문의 종류" }), select,
      element("label", { htmlFor: "contact-message", textContent: "내용" }), message,
      element("p", { className: "site-footer__address" }, ["받는 주소 ", element("strong", { textContent: EMAIL })]),
      status,
      element("div", { className: "site-footer__actions" }, [send, copy, close]),
    ]);
    dialog.setAttribute("aria-labelledby", "contact-title");
    const sync = () => { send.href = mailto(select.value, message.value); };
    select.addEventListener("change", () => {
      if (!message.value.trim() || Object.values(TOPICS).some(({ body }) => body === message.value)) {
        message.value = TOPICS[select.value].body;
      }
      sync();
    });
    message.addEventListener("input", sync);
    copy.addEventListener("click", async () => {
      try {
        await navigator.clipboard.writeText(EMAIL);
        status.textContent = "메일 주소를 복사했어요.";
      } catch {
        status.textContent = "복사하지 못했어요. 주소를 직접 적어 주세요: " + EMAIL;
      }
    });
    close.addEventListener("click", () => dialog.close());
    dialog.addEventListener("click", event => { if (event.target === dialog) dialog.close(); });
    sync();
    return { dialog, select, message, sync };
  }

  for (const footer of document.querySelectorAll("[data-site-footer]")) {
    const info = footer.dataset.info ?? "info.html";
    const contact = contactDialog();
    const open = element("button", { type: "button", className: "site-footer__button", textContent: "문의하기" });
    open.addEventListener("click", () => {
      contact.select.value = footer.dataset.topic || "data";
      contact.message.value = TOPICS[contact.select.value].body;
      contact.sync();
      contact.dialog.showModal();
    });
    footer.append(
      element("nav", { className: "site-footer__links", ariaLabel: "서비스 정보" }, [
        open,
        element("a", { href: info + "#privacy", textContent: "개인정보처리방침" }),
        element("a", { href: info + "#sources", textContent: "출처" }),
      ]),
      element("p", { className: "site-footer__copyright", textContent: "© 2026 놀퀴즈. All rights reserved." }),
      contact.dialog,
    );
  }
})();
