# The pilot in Padrauna

## 1. Steps

Go to the next step only when the last column is true.

| Step | Who | How long | Go on when |
|---|---|---|---|
| 1. Team test | 5 to 10 of our own people, internal test track | 1 week | Every line of section 2 works on real phones |
| 2. Closed test | 20 to 25 local people, at least 12 all the time | 14 days or more | No critical fault, and feedback is handled |
| 3. Workers | 60 or more checked workers | At the same time | At least 5 in each of the five services |
| 4. Soft launch | One part of the town | 2 weeks | 7 of 10 requests get an answer within 2 hours |
| 5. Whole town | All places in the list | – | Stable for 2 weeks |

Without enough workers, the first customers find nobody and never come back. So step 3 is the most important one.

## 2. What every tester does

Two people work together, one as customer and one as worker. Then they change places.

- [ ] Install the app, choose the language, choose the area
- [ ] Sign in with the own number
- [ ] Worker: register completely, with a photo
- [ ] Customer: find this worker, call him, send a request with a photo
- [ ] Worker: get the message with the phone locked, accept, open the map
- [ ] Both: move the job to another time
- [ ] Worker: start and finish. Customer: confirm and write a review
- [ ] Cancel one job, decline one request
- [ ] Switch off the internet, send something, switch it on again
- [ ] Ask the team a question in Help and support

**Phones:** at least one Xiaomi, one of Vivo, Oppo or Realme, one Samsung, and one cheap phone with 2 or 3 GB of memory.

## 3. Speed

Measure on the cheap phone with mobile data. Use a stopwatch, three times each, and write down the middle value.

| What | Goal | Measured |
|---|---|---|
| First start until the services appear | under 4 seconds | |
| Second start | under 2 seconds | |
| Search until the workers appear | under 2 seconds | |
| Sending a request without a photo | under 3 seconds | |
| Scrolling through a long list | no jumping | |
| Size of the download in the Play Store | under 30 MB | |

Before that, you can check scrolling at home for free: `bash scripts/dev.sh`, then `bash scripts/fill_sample.sh`, then `bash scripts/run_app.sh --speed` with a real phone on USB.

## 4. Questions for customers and workers

Watch without helping. Ask afterwards:

1. What did you want to do? Did it work?
2. Where did you have to think?
3. Which word did you not understand?
4. Would you use it again? Why, or why not?
5. Worker: is the request clear enough to decide?
6. Customer: what do you need to know before you trust a worker?

If two people are stuck at the same place, we change it.

## 5. कामगार के लिए: एक पन्ने की जानकारी

इसे छापकर कामगार को दें और साथ बैठकर एक बार करके दिखाएँ (लगभग 20 मिनट)।

**KaamMitra क्या है?** यह ऐप आपके इलाके के ग्राहकों को आपसे जोड़ता है। काम और दाम आप खुद तय करते हैं। ग्राहक पैसे सीधे आपको देता है।

**शुरू करें**

1. ऐप खोलें, "हिन्दी" चुनें और कामगार मोड चुनें।
2. अपने मोबाइल नंबर से साइन इन करें। SMS में आया कोड डालें।
3. अपना नाम, काम, अनुभव, इलाका और समय भरें। अपनी साफ़ फ़ोटो लगाएँ।
4. प्रोफ़ाइल जाँच के लिए भेजें। हमारी टीम आपको कॉल करेगी और पहचान पत्र देखेगी। हम उसकी फ़ोटो या नंबर नहीं रखते।

**काम आने पर**

1. सूचना खोलें और जल्दी जवाब दें। देर होने पर ग्राहक किसी और को बुला लेता है।
2. स्वीकार करने के बाद ग्राहक का नंबर और पता दिखता है। पहले कॉल करें।
3. पहुँचकर ऐप में काम शुरू करें। पूरा होने पर "काम पूरा हो गया" दबाएँ।
4. ग्राहक से रिव्यू लिखने को कहें। अच्छे रिव्यू से आप ऊपर दिखते हैं।

**ध्यान रखें**

- काम शुरू करने से पहले दाम तय करें।
- समय न हो तो अपनी स्थिति "आज व्यस्त" कर दें।
- न आ सकें तो पहले ही बता दें। बार-बार रद्द करने से आप नीचे दिखेंगे।
- **लॉगिन कोड किसी को न दें, हमें भी नहीं।** KaamMitra कभी कोड या पैसे नहीं माँगता।
- खतरा हो तो 112 पर कॉल करें। शिकायत ऐप में "मदद और सहायता" से करें।

मदद का नंबर: ______________________

## 6. For our people who visit workers

- Bring: a charged phone with mobile data, this page printed, a list of streets.
- If somebody cannot use the app alone: portal > Workers > Prepare a profile. The worker signs in later with the same number and takes it over.
- Never sign in for somebody. The code belongs to the worker alone.
- Look at the identity card. Do not photograph it and do not write down its number.
- Do not promise a number of jobs or an income.

## 7. Every evening during the pilot

| Number | Where | Good |
|---|---|---|
| Requests today | Portal > Statistics | grows |
| Answered | same | 7 of 10 or more |
| Finished jobs | same | grows |
| Complaints open longer than a day | Portal > Jobs | 0 |
| Crashes | Firebase console > Crashlytics | below 1 in 100 starts |
| Cost today | Google Cloud console > Billing | as expected |

After four weeks we decide together about paid plans (module M17). Not earlier: workers pay only for something that already brings them work.
