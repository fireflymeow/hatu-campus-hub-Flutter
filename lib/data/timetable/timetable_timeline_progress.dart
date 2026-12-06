const _cardDelay = 50;
const _cardDuration = 250;
const _dateDuration = 140;
const _axisDuration = 180;

int _cardsEnd(int count) => count > 0 ? _cardDelay * count + _cardDuration : 0;

int timelineEntranceDuration(int count) =>
    _cardsEnd(count) + _dateDuration + _axisDuration;

double timelineCardProgress(double elapsed, int index) =>
    ((elapsed - _cardDelay * (index + 1)) / _cardDuration).clamp(0.0, 1.0);

double timelineDateProgress(double elapsed, int count) =>
    ((elapsed - _cardsEnd(count)) / _dateDuration).clamp(0.0, 1.0);

double timelineAxisProgress(double elapsed, int count) =>
    ((elapsed - _cardsEnd(count) - _dateDuration) / _axisDuration).clamp(
      0.0,
      1.0,
    );
